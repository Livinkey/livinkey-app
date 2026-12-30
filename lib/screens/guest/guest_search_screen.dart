import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/constants.dart';
import '../../utils/helpers.dart';
import '../../services/api_service.dart';
import '../../widgets/guest/pg_card.dart';
import '../../widgets/guest/city_filter_bar.dart';
import '../../widgets/guest/pg_detail_modal.dart';
import '../../models/pg_model.dart';
import '../../widgets/common/snackbar_helper.dart';
import 'guest_screen.dart';

class GuestSearchScreen extends StatefulWidget {
  const GuestSearchScreen({super.key});

  @override
  State<GuestSearchScreen> createState() => _GuestSearchScreenState();
}

class _GuestSearchScreenState extends State<GuestSearchScreen>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  @override
  bool get wantKeepAlive => true;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  String _selectedCity = kAllCities;
  bool _isFocused = false;
  bool _isRefreshing = false;
  bool _isLoading = true;

  final ApiService _api = ApiService();

  List<PgModel> _allPgs = [];
  List<PgModel> _searchResults = [];

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: kFadeDuration,
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOutCubic),
    );
    _searchFocusNode.addListener(() {
      setState(() {
        _isFocused = _searchFocusNode.hasFocus;
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fadeController.forward();
      _loadPGs();
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadPGs() async {
    setState(() => _isLoading = true);
    try {
      // Always load every PG; search and city filtering happen on screen.
      final response = await _api.getPublicPGs();
      if (response['success'] && response['data'] != null) {
        final data = response['data'] as List;
        _allPgs = data.map((pg) => PgModel.fromJson(pg)).toList();
        _searchResults = _matching();
        // Enrich with floors so vacant = completely empty rooms only
        await _enrichPgsWithEmptyRooms();
      } else {
        SnackbarHelper.showError(
          context,
          response['message'] ?? 'Unable to load PGs. Please try again.',
        );
      }
    } catch (e) {
      SnackbarHelper.showError(
        context,
        'Unable to load PGs right now. Please check your connection and try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Enrich PGs that lack floors data by fetching details so emptyRoomsCount works.
  Future<void> _enrichPgsWithEmptyRooms() async {
    if (_allPgs.isEmpty) return;
    final futures = _allPgs.asMap().entries.map((entry) async {
      final index = entry.key;
      final pg = entry.value;
      if (pg.floors.isNotEmpty || pg.vacantRooms != null) return; // server already sent the count
      try {
        final response = await _api.getPublicPGDetails(pg.id);
        if (response['success'] == true && response['data'] != null) {
          final detail = PgModel.fromJson(response['data']);
          if (detail.floors.isNotEmpty && mounted) {
            _allPgs[index] = pg.copyWith(
              totalRooms: pg.totalRooms > 0 ? pg.totalRooms : detail.totalRooms,
              totalCapacity: pg.totalCapacity > 0 ? pg.totalCapacity : detail.totalCapacity,
              totalOccupied: pg.totalOccupied > 0 ? pg.totalOccupied : detail.totalOccupied,
              coverImage: pg.coverImage ?? detail.coverImage,
              images: pg.images.isNotEmpty ? pg.images : detail.images,
              amenityNames: pg.amenityNames.isNotEmpty ? pg.amenityNames : detail.amenityNames,
              floors: detail.floors,
              reviews: pg.reviews.isNotEmpty ? pg.reviews : detail.reviews,
            );
          }
        }
      } catch (_) {}
    });
    await Future.wait(futures);
    if (mounted) {
      setState(() => _searchResults = _matching());
    }
  }

  /// PGs that match both the chosen city and the typed text.
  List<PgModel> _matching() {
    if (_selectedCity != kAllCities && !_allPgs.any((pg) => pgInCity(pg, _selectedCity))) {
      _selectedCity = kAllCities;
    }
    final q = _searchQuery.toLowerCase();
    return _allPgs.where((pg) {
      if (!pgInCity(pg, _selectedCity)) return false;
      return q.isEmpty ||
          pg.name.toLowerCase().contains(q) ||
          pg.city.toLowerCase().contains(q) ||
          pg.location.toLowerCase().contains(q) ||
          pg.amenityNames.any((a) => a.toLowerCase().contains(q)) ||
          pg.rent.toString().contains(q);
    }).toList();
  }

  void _openDrawer() {
    final state = context.findAncestorStateOfType<GuestScreenState>();
    state?.openDrawer();
  }

  Future<void> _handleRefresh() async {
    setState(() => _isRefreshing = true);
    await _loadPGs();
    if (mounted) {
      setState(() => _isRefreshing = false);
    }
  }

  void _performSearch(String query) {
    setState(() {
      _searchQuery = query;
      _searchResults = _matching();
    });
  }

  void _showPgDetail(PgModel pg) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => PgDetailModal(pg: pg),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final double bottomNavHeight = 76.0;
    final double bottomSafeArea = MediaQuery.of(context).padding.bottom;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: kLivinkeyBlack,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: kLivinkeyGreen.withOpacity(0.08),
                  shape: BoxShape.circle,
                  border: Border.all(color: kLivinkeyGreen.withOpacity(0.15)),
                ),
                child: const SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    valueColor: AlwaysStoppedAnimation<Color>(kLivinkeyGreen),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Searching PGs...',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Please wait a moment',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.35),
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: kLivinkeyBlack,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: kLivinkeyBlack,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: const Icon(Icons.menu_rounded, color: Colors.white, size: 20),
          ),
          onPressed: _openDrawer,
        ),
        title: const Text(
          'Search PGs',
          style: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFFFF9800).withOpacity(0.22),
                  const Color(0xFFFF9800).withOpacity(0.06),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFFF9800).withOpacity(0.25),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF9800).withOpacity(0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PulsingDot(),
                  SizedBox(width: 6),
                  Text(
                    'Guest',
                    style: TextStyle(
                      color: Color(0xFFFF9800),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _handleRefresh,
        color: kLivinkeyGreen,
        backgroundColor: kLivinkeyBlack,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: Column(
              children: [
                // Compact search bar so results list gets more space
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: _isFocused
                            ? [kLivinkeyGreen.withOpacity(0.10), kLivinkeyGreen.withOpacity(0.03)]
                            : [Colors.white.withOpacity(0.05), Colors.white.withOpacity(0.02)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _isFocused ? kLivinkeyGreen.withOpacity(0.45) : Colors.white.withOpacity(0.08),
                        width: _isFocused ? 1.5 : 1,
                      ),
                      boxShadow: _isFocused
                          ? [BoxShadow(color: kLivinkeyGreen.withOpacity(0.12), blurRadius: 14, offset: const Offset(0, 4))]
                          : [],
                    ),
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w500),
                      decoration: InputDecoration(
                        hintText: 'Search by name, city, rent...',
                        hintStyle: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 13),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: _isFocused ? kLivinkeyGreen : kLivinkeyGreen.withOpacity(0.6),
                          size: 20,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.08),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.close_rounded,
                                    color: Colors.white.withOpacity(0.6),
                                    size: 14,
                                  ),
                                ),
                                onPressed: () {
                                  setState(() {
                                    _searchController.clear();
                                    _searchQuery = '';
                                  });
                                  _performSearch('');
                                  HapticFeedback.selectionClick();
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        isDense: true,
                      ),
                      onChanged: (value) {
                        _performSearch(value);
                      },
                    ),
                  ),
                ),

                CityFilterBar(
                  cities: citiesOf(_allPgs),
                  selected: _selectedCity,
                  onSelected: (city) => setState(() {
                    _selectedCity = city;
                    _searchResults = _matching();
                  }),
                ),
                if (citiesOf(_allPgs).isNotEmpty) const SizedBox(height: 6),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Container(
                        width: 3,
                        height: 12,
                        decoration: BoxDecoration(
                          color: kLivinkeyGreen.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${_searchResults.length} PG${_searchResults.length != 1 ? 's' : ''} found',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.45),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // Main results area – Expanded for maximum scroll space
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, bottomNavHeight + bottomSafeArea + 4),
                    child: _searchResults.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.04),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.search_off_rounded,
                                    color: Colors.white.withOpacity(0.15),
                                    size: 48,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'No PGs found',
                                  style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 14.5, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Try adjusting your search',
                                  style: TextStyle(color: Colors.white.withOpacity(0.2), fontSize: 12),
                                ),
                              ],
                            ),
                          )
                        : GridView.builder(
                            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                            padding: const EdgeInsets.only(bottom: 12),
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: MediaQuery.of(context).size.width < 360 ? 1 : 2,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: MediaQuery.of(context).size.width < 360 ? 1.35 : 0.78,
                            ),
                            itemCount: _searchResults.length,
                            itemBuilder: (context, index) {
                              return TweenAnimationBuilder<double>(
                                duration: Duration(milliseconds: 280 + (index * 40)),
                                curve: Curves.easeOutCubic,
                                tween: Tween(begin: 0.0, end: 1.0),
                                builder: (context, value, child) {
                                  return Opacity(
                                    opacity: value,
                                    child: Transform.translate(
                                      offset: Offset(0, 12 * (1 - value)),
                                      child: child,
                                    ),
                                  );
                                },
                                child: PgCard(
                                  pg: _searchResults[index],
                                  onTap: () => _showPgDetail(_searchResults[index]),
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot();

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.4, end: 1.0).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
      ),
      child: const Icon(Icons.circle, color: Color(0xFFFF9800), size: 8),
    );
  }
}