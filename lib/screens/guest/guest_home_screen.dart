import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/constants.dart';
import '../../utils/helpers.dart';
import '../../services/api_service.dart';
import '../../services/app_events.dart';
import '../../services/notification_service.dart';
import '../../widgets/guest/pg_list.dart';
import '../../widgets/guest/city_filter_bar.dart';
import '../../widgets/guest/pg_detail_modal.dart';
import '../../models/pg_model.dart';
import '../../widgets/common/snackbar_helper.dart';
import '../common/notification_screen.dart';
import 'guest_screen.dart';
import 'guest_feedback_screen.dart';

class GuestHomeScreen extends StatefulWidget {
  const GuestHomeScreen({super.key});

  @override
  State<GuestHomeScreen> createState() => _GuestHomeScreenState();
}

class _GuestHomeScreenState extends State<GuestHomeScreen>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  @override
  bool get wantKeepAlive => true;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  String _selectedFilter = 'All';
  String _selectedCity = kAllCities;
  String _guestName = 'Guest User';
  String _greeting = 'Good Morning';
  bool _isRefreshing = false;
  bool _isLoading = true;
  bool _isTenantViewingAsGuest = false;
  String? _profilePicture; // ============================================================
  // ADDED: Profile picture for tenants viewing as guest
  // ============================================================
  String _placeholderInitials = '';

  final ApiService _api = ApiService();

  List<PgModel> _allPgs = [];
  List<PgModel> _filteredPgs = [];
  int _totalPGs = 0;
  int _vacantCount = 0;

  @override
  void initState() {
    super.initState();
    AppEvents.refreshTick.addListener(_onAppRefresh);
    _fadeController = AnimationController(duration: kFadeDuration, vsync: this);
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(
          CurvedAnimation(parent: _fadeController, curve: Curves.easeOutCubic),
        );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fadeController.forward();
      _loadData();
    });
  }

  @override
  void dispose() {
    AppEvents.refreshTick.removeListener(_onAppRefresh);
    _fadeController.dispose();
    super.dispose();
  }

  void _onAppRefresh() {
    if (mounted && !_isLoading) _loadData(silent: true);
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      // Fire every request at once instead of one after another.
      final dashFuture = _api.getGuestDashboard();
      final pgsFuture = _api.getPublicPGs();
      try {
        final dashRes = await dashFuture;

        if (dashRes['success'] == true) {
          final data = dashRes['data'];
          if (data != null && data is Map<String, dynamic>) {
            _guestName =
                data['name']?.toString() ??
                data['full_name']?.toString() ??
                'Guest User';
            // Always use local device time for greeting (API greeting can be wrong timezone)
            _greeting = getTimeOfDay();
            _totalPGs = data['total_pgs'] ?? 0;
            _isTenantViewingAsGuest =
                data['is_tenant_viewing_as_guest'] ?? false;
            _placeholderInitials = data['placeholder_initials'] ?? '';

            // ============================================================
            // FIXED: Only get profile picture if tenant is viewing as guest
            // Real guests should NOT have a profile picture
            // ============================================================
            if (_isTenantViewingAsGuest) {
              _profilePicture = data['profile_picture']?.toString();
            } else {
              _profilePicture = null; // Real guests have no profile picture
            }
          }
        }
      } catch (dashError) {
        _guestName = 'Guest User';
        _greeting = getTimeOfDay();
        _totalPGs = 0;
        _isTenantViewingAsGuest = false;
        _profilePicture = null;
        _placeholderInitials = '';
      }

      try {
        final pgsRes = await pgsFuture;

        if (pgsRes['success'] == true && pgsRes['data'] != null) {
          final data = pgsRes['data'];
          if (data is List) {
            _allPgs = data.map((pg) => PgModel.fromJson(pg)).toList();
            _vacantCount =
                pgsRes['vacant_count'] ??
                _allPgs.where((pg) => pg.statusText == 'Vacant').length;

            if (_totalPGs == 0) {
              _totalPGs = _allPgs.length;
            }

            _applyFilter();
            // Enrich with floors so vacant = completely empty rooms only
            _enrichPgsWithEmptyRooms(); // background; list is already visible
          } else {
            if (data is Map<String, dynamic> && data['data'] is List) {
              final innerData = data['data'] as List;
              _allPgs = innerData.map((pg) => PgModel.fromJson(pg)).toList();
              _vacantCount = _allPgs
                  .where((pg) => pg.statusText == 'Vacant')
                  .length;
              if (_totalPGs == 0) {
                _totalPGs = _allPgs.length;
              }
              _applyFilter();
              _enrichPgsWithEmptyRooms(); // background; list is already visible
            } else {
              _allPgs = [];
              _filteredPgs = [];
              _vacantCount = 0;
              _totalPGs = 0;
            }
          }
        } else {
          _allPgs = [];
          _filteredPgs = [];
          _vacantCount = 0;
          _totalPGs = 0;
        }
      } catch (pgsError) {
        _allPgs = [];
        _filteredPgs = [];
        _vacantCount = 0;
        _totalPGs = 0;
      }

      // Notifications must not hold up the PG list.
      NotificationService()
          .refresh(isTenant: _isTenantViewingAsGuest)
          .catchError((_) {});

      if (_allPgs.isEmpty && _totalPGs == 0) {
        SnackbarHelper.showWarning(
          context,
          'No PGs available at the moment. Please try again later.',
        );
      }
    } catch (e) {
      if (mounted) {
        SnackbarHelper.showError(
          context,
          'Unable to load PGs right now. Please pull to refresh or try again later.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _applyFilter() {
    setState(() {
      // A city that no longer has PGs falls back to "All".
      if (_selectedCity != kAllCities &&
          !_allPgs.any((pg) => pgInCity(pg, _selectedCity))) {
        _selectedCity = kAllCities;
      }
      _filteredPgs = _allPgs
          .where((pg) => pgInCity(pg, _selectedCity))
          .where(
            (pg) =>
                _selectedFilter == 'All' || pg.statusText == _selectedFilter,
          )
          .toList();
    });
  }

  /// Enrich PGs that lack floors data by fetching details so emptyRoomsCount works.
  /// Mirrors the web app's countEmptyRooms / enrichPGsWithEmptyRooms logic.
  Future<void> _enrichPgsWithEmptyRooms() async {
    if (_allPgs.isEmpty) return;
    final futures = _allPgs.asMap().entries.map((entry) async {
      final index = entry.key;
      final pg = entry.value;
      if (pg.floors.isNotEmpty || pg.vacantRooms != null)
        return; // server already sent the count
      try {
        final response = await _api.getPublicPGDetails(pg.id);
        if (response['success'] == true && response['data'] != null) {
          final detail = PgModel.fromJson(response['data']);
          if (detail.floors.isNotEmpty && mounted) {
            _allPgs[index] = pg.copyWith(
              totalRooms: pg.totalRooms > 0 ? pg.totalRooms : detail.totalRooms,
              totalCapacity: pg.totalCapacity > 0
                  ? pg.totalCapacity
                  : detail.totalCapacity,
              totalOccupied: pg.totalOccupied > 0
                  ? pg.totalOccupied
                  : detail.totalOccupied,
              coverImage: pg.coverImage ?? detail.coverImage,
              images: pg.images.isNotEmpty ? pg.images : detail.images,
              amenityNames: pg.amenityNames.isNotEmpty
                  ? pg.amenityNames
                  : detail.amenityNames,
              floors: detail.floors,
              reviews: pg.reviews.isNotEmpty ? pg.reviews : detail.reviews,
            );
          }
        }
      } catch (_) {
        // Keep original if detail fetch fails
      }
    });
    await Future.wait(futures);
    if (mounted) {
      _applyFilter();
    }
  }

  void _openDrawer() {
    final state = context.findAncestorStateOfType<GuestScreenState>();
    state?.openDrawer();
  }

  // ============================================================
  // ADDED: Open Feedback Screen
  // ============================================================
  void _openFeedback() {
    hapticFeedback();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const GuestFeedbackScreen()),
    );
  }

  Future<void> _handleRefresh() async {
    setState(() => _isRefreshing = true);
    await _loadData();
    if (mounted) {
      setState(() => _isRefreshing = false);
      if (_allPgs.isNotEmpty) {
        SnackbarHelper.showSuccess(context, 'Refreshed successfully!');
      }
    }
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

  double _getLogoSize(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    // Much larger logo for better visibility
    if (screenWidth >= 600) {
      return 220.0;
    } else if (screenWidth >= 400) {
      return 160.0;
    } else {
      return 130.0;
    }
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Good Morning';
    if (hour >= 12 && hour < 17) return 'Good Afternoon';
    if (hour >= 17 && hour < 21) return 'Good Evening';
    return 'Good Night';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final double logoSize = _getLogoSize(context);
    final double bottomNavHeight = 76.0;
    final double bottomSafeArea = MediaQuery.of(context).padding.bottom;
    // Screen height, not body height: opening the keyboard must not switch layouts.
    final bool compact = MediaQuery.of(context).size.height < 700;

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
                'Loading PGs...',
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
      extendBodyBehindAppBar: false,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: kLivinkeyBlack,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 72,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: const Icon(
              Icons.menu_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          onPressed: _openDrawer,
        ),
        title: Image.asset(kGeneralLogo, height: logoSize, width: logoSize),
        centerTitle: false,
        actions: [
          // ============================================================
          // ADDED: Feedback Icon Button
          // ============================================================
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: const Icon(
                Icons.feedback_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            onPressed: _openFeedback,
          ),
          const _NotificationBell(),
          // Very narrow phones: the body already says "Viewing as Guest".
          if (MediaQuery.of(context).size.width >= 360)
            Container(
              margin: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    _isTenantViewingAsGuest
                        ? kLivinkeyGreen.withOpacity(0.22)
                        : const Color(0xFFFF9800).withOpacity(0.22),
                    _isTenantViewingAsGuest
                        ? kLivinkeyGreen.withOpacity(0.06)
                        : const Color(0xFFFF9800).withOpacity(0.06),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _isTenantViewingAsGuest
                      ? kLivinkeyGreen.withOpacity(0.25)
                      : const Color(0xFFFF9800).withOpacity(0.25),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _isTenantViewingAsGuest
                        ? kLivinkeyGreen.withOpacity(0.12)
                        : const Color(0xFFFF9800).withOpacity(0.12),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PulsingDot(
                      isTenantViewingAsGuest: _isTenantViewingAsGuest,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _isTenantViewingAsGuest ? 'Tenant (Guest)' : 'Guest',
                      style: TextStyle(
                        color: _isTenantViewingAsGuest
                            ? kLivinkeyGreen
                            : const Color(0xFFFF9800),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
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
            child: CollapsingHeaderBody(
              compact: compact,
              header: [
                // Compact header so the PG list gets maximum vertical space on small devices
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 3,
                            height: 12,
                            decoration: BoxDecoration(
                              color: kLivinkeyGreen,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _greeting,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.5),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Padding(
                        padding: const EdgeInsets.only(left: 11),
                        child: ShaderMask(
                          shaderCallback: (bounds) => LinearGradient(
                            colors: [
                              Colors.white,
                              Colors.white.withOpacity(0.85),
                            ],
                          ).createShader(bounds),
                          child: Text(
                            _guestName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (_isTenantViewingAsGuest)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: kLivinkeyGreen.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: kLivinkeyGreen.withOpacity(0.2),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: kLivinkeyGreen.withOpacity(0.8),
                                size: 12,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Viewing as Guest',
                                style: TextStyle(
                                  color: kLivinkeyGreen.withOpacity(0.8),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                // More compact promo / stats card
                Container(
                  margin: const EdgeInsets.fromLTRB(20, 10, 20, 2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        kLivinkeyGreen.withOpacity(0.14),
                        kLivinkeyGreen.withOpacity(0.02),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kLivinkeyGreen.withOpacity(0.18)),
                    boxShadow: [
                      BoxShadow(
                        color: kLivinkeyGreen.withOpacity(0.06),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [kLivinkeyGreen, Color(0xFF66BB6A)],
                          ),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: kLivinkeyGreen.withOpacity(0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.home_rounded,
                          color: Colors.black,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isTenantViewingAsGuest
                                  ? 'Browse PGs as Guest'
                                  : 'Find your perfect home',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.95),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _totalPGs > 0
                                  ? '$_totalPGs PGs available right now'
                                  : 'No PGs available at the moment',
                              style: TextStyle(
                                color: _totalPGs > 0
                                    ? Colors.white.withOpacity(0.55)
                                    : Colors.orange.withOpacity(0.7),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_vacantCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: kLivinkeyGreen.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: kLivinkeyGreen.withOpacity(0.3),
                            ),
                          ),
                          child: Text(
                            '$_vacantCount Vacant',
                            style: const TextStyle(
                              color: kLivinkeyGreen,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // City first (where), then availability (what).
                CityFilterBar(
                  cities: citiesOf(_allPgs),
                  selected: _selectedCity,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  onSelected: (city) {
                    _selectedCity = city;
                    _applyFilter();
                  },
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildFilterChip('All', Icons.grid_view_rounded),
                        const SizedBox(width: 8),
                        _buildFilterChip(
                          'Vacant',
                          Icons.check_circle_outline_rounded,
                        ),
                        const SizedBox(width: 8),
                        _buildFilterChip('Full Occupied', Icons.block_rounded),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              content: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  compact
                      ? bottomSafeArea + 4
                      : bottomNavHeight + bottomSafeArea + 4,
                ),
                child: _filteredPgs.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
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
                                  Icons.home_work_rounded,
                                  color: Colors.white.withOpacity(0.15),
                                  size: 48,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _allPgs.isEmpty
                                    ? 'No PGs available'
                                    : 'No matching PGs',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.4),
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _allPgs.isEmpty
                                    ? 'Check back later for new listings'
                                    : 'Try a different filter',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.2),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextButton(
                                onPressed: _handleRefresh,
                                child: const Text(
                                  'Refresh',
                                  style: TextStyle(
                                    color: kLivinkeyGreen,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : PgList(
                        pgs: _filteredPgs,
                        onTap: _showPgDetail,
                        compact: compact,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, IconData icon) {
    final isSelected = _selectedFilter == label;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = label;
          _applyFilter();
        });
        HapticFeedback.selectionClick();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: [kLivinkeyGreen, Color(0xFF66BB6A)],
                )
              : LinearGradient(
                  colors: [
                    Colors.white.withOpacity(0.06),
                    Colors.white.withOpacity(0.02),
                  ],
                ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? kLivinkeyGreen : Colors.white.withOpacity(0.08),
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: kLivinkeyGreen.withOpacity(0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.black : Colors.white.withOpacity(0.5),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected
                    ? Colors.black
                    : Colors.white.withOpacity(0.65),
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// _PulsingDot receives isTenantViewingAsGuest as parameter
// ============================================================
class _PulsingDot extends StatefulWidget {
  final bool isTenantViewingAsGuest;

  const _PulsingDot({required this.isTenantViewingAsGuest});

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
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
      opacity: Tween<double>(
        begin: 0.4,
        end: 1.0,
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
      child: Icon(
        Icons.circle,
        color: widget.isTenantViewingAsGuest
            ? kLivinkeyGreen
            : const Color(0xFFFF9800),
        size: 8,
      ),
    );
  }
}

class _NotificationBell extends StatefulWidget {
  const _NotificationBell();

  @override
  State<_NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<_NotificationBell> {
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _updateCount();
    NotificationService().notificationsStream.listen((_) {
      if (mounted) _updateCount();
    });
  }

  void _updateCount() {
    setState(() {
      _unreadCount = NotificationService().unreadCount;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IconButton(
          icon: Icon(
            Icons.notifications_none_rounded,
            color: Colors.white.withOpacity(0.8),
            size: 26,
          ),
          onPressed: () {
            hapticFeedback();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const NotificationScreen(isTenant: false),
              ),
            ).then((_) => _updateCount());
          },
        ),
        if (_unreadCount > 0)
          Positioned(
            right: 4,
            top: 4,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              child: Text(
                _unreadCount > 9 ? '9+' : '$_unreadCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}
