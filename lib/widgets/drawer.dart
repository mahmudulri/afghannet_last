import 'dart:io';

import 'package:afghannet/controllers/dashboard_controller.dart';
import 'package:afghannet/controllers/sign_in_controller.dart';
import 'package:afghannet/global_controller/languages_controller.dart';
import 'package:afghannet/global_controller/page_controller.dart';
import 'package:afghannet/pages/homepages.dart';
import 'package:afghannet/screens/change_password_screen.dart';
import 'package:afghannet/screens/change_pin.dart';
import 'package:afghannet/screens/commission_group_screen.dart';
import 'package:afghannet/screens/helpscreen.dart';
import 'package:afghannet/screens/profile_screen.dart';
import 'package:afghannet/screens/selling_price_screen.dart';
import 'package:afghannet/screens/sign_in_screen.dart';
import 'package:afghannet/utils/colors.dart';
import 'package:afghannet/utils/strings.dart';
import 'package:afghannet/widgets/custom_text.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../global_controller/fcm_device_token_controller.dart';
import 'package:afghannet/widgets/app_social_links_sheet.dart';
import 'package:afghannet/widgets/support_contacts_sheet.dart';

import '../helpers/language_changer.dart';

class MyDrawer extends StatefulWidget {
  const MyDrawer({super.key});

  @override
  State<MyDrawer> createState() => _MyDrawerState();
}

class _MyDrawerState extends State<MyDrawer> {
  final DashboardController dashboardController =
      Get.find<DashboardController>();

  final LanguagesController languagesController = Get.put(
    LanguagesController(),
  );

  final Mypagecontroller mypagecontroller = Get.find<Mypagecontroller>();

  final SignInController signInController = Get.find<SignInController>();

  final GetStorage box = GetStorage();

  String _version = '';

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    final packageInfo = await PackageInfo.fromPlatform();

    if (!mounted) return;

    setState(() {
      _version = packageInfo.version;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      width: MediaQuery.of(context).size.width * .86,
      backgroundColor: const Color(0xFFFBF9FD),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Obx(() {
        if (dashboardController.deactiveStatus.value == "Deactivated") {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Text(
                dashboardController.deactivateMessage.value.toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF4D4654),
                ),
              ),
            ),
          );
        }

        return Column(
          children: [
            _buildProfileHeader(context),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                children: [
                  // All drawer menu items share a single compact surface.
                  _buildMenuSurface(
                    children: [
                      _buildDrawerItem(
                        assetPath: "assets/icons/drawerguide.png",
                        title: languagesController.tr("GUIDE"),
                        iconColor: const Color(0xFFEE8D54),
                        iconBackground: const Color(0xFFFFF1E8),
                        onTap: () => _openPage(context, Helpscreen()),
                      ),
                      _divider(),
                      LanguageSelectorButton(
                        child: _buildDrawerItem(
                          assetPath: "assets/icons/drawerlanguage.png",
                          title: languagesController.tr("LANGUAGES"),
                          iconColor: AppColors.primaryColor,
                          iconBackground: AppColors.primaryColor.withOpacity(
                            .10,
                          ),
                          trailing: Obx(
                            () => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryColor.withOpacity(.08),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                languagesController.selectedlan.value,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryColor,
                                ),
                              ),
                            ),
                          ),
                          // Tap is handled by LanguageSelectorButton.
                          onTap: null,
                        ),
                      ),
                      _divider(),
                      _buildDrawerItem(
                        assetPath: "assets/icons/drawerprofile.png",
                        title: languagesController.tr("PROFILE"),
                        iconColor: const Color(0xFF278A64),
                        iconBackground: const Color(0xFFEAF7F1),
                        onTap: () => _openPage(context, ProfileScreen()),
                      ),
                      _divider(),
                      _buildDrawerItem(
                        assetPath: "assets/icons/key.png",
                        title: languagesController.tr("CHANGE_PIN"),
                        iconColor: const Color(0xFF6B73F1),
                        iconBackground: const Color(0xFFEEF0FF),
                        onTap: () => _openPage(context, ChangePinScreen()),
                      ),
                      _divider(),
                      _buildDrawerItem(
                        assetPath: "assets/icons/padlock.png",
                        title: languagesController.tr("CHANGE_PASSWORD"),
                        iconColor: const Color(0xFF8B59B0),
                        iconBackground: const Color(0xFFF5ECFA),
                        onTap: () => _openPage(context, ChangePasswordScreen()),
                      ),
                      _divider(),
                      _buildDrawerItem(
                        assetPath: "assets/icons/faq.png",
                        title: languagesController.tr("SET_SALE_PRICE"),
                        iconColor: const Color(0xFFE25454),
                        iconBackground: const Color(0xFFFFEEEE),
                        onTap: () => _openPage(context, SellingPriceScreen()),
                      ),
                      _divider(),
                      _buildDrawerItem(
                        assetPath: "assets/icons/discount.png",
                        title: languagesController.tr("COMMISSION_GROUP"),
                        iconColor: AppColors.primaryColor,
                        iconBackground: AppColors.primaryColor.withOpacity(.10),
                        onTap: () =>
                            _openPage(context, CommissionGroupScreen()),
                      ),
                      _divider(),
                      _buildDrawerItem(
                        icon: Icons.logout_rounded,
                        title: languagesController.tr("LOGOUT"),
                        iconColor: const Color(0xFFE24B4A),
                        iconBackground: const Color(0xFFFFECEC),
                        titleColor: const Color(0xFFE24B4A),
                        arrowColor: const Color(0xFFE24B4A),
                        onTap: () => _showLogoutDialog(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildSupportArea(context),
                  const SizedBox(height: 9),
                  Center(
                    child: Text(
                      "${languagesController.tr("VERSION")}: "
                      "${_version.isEmpty ? '...' : _version}",
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF9B94A1),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildProfileHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 12,
        12,
        12,
      ),
      decoration: BoxDecoration(
        color: AppColors.primaryColor,
        borderRadius: const BorderRadius.only(bottomRight: Radius.circular(28)),
      ),
      child: Obx(() {
        final userInfo =
            dashboardController.alldashboardData.value.data?.userInfo;

        final profileImageUrl = userInfo?.profileImageUrl;

        final resellerName = userInfo?.resellerName?.toString() ?? '';

        final resellerGroup =
            dashboardController.alldashboardData.value.data?.resellerGroup
                ?.toString() ??
            '';

        return Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.18),
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: Colors.white.withOpacity(.20)),
                image: profileImageUrl != null && profileImageUrl.isNotEmpty
                    ? DecorationImage(
                        image: NetworkImage(profileImageUrl),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: profileImageUrl == null || profileImageUrl.isEmpty
                  ? const Icon(
                      Icons.person_rounded,
                      color: Colors.white,
                      size: 25,
                    )
                  : null,
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KText(
                    text: resellerName,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                  if (resellerGroup.isNotEmpty &&
                      resellerGroup.toLowerCase() != "null") ...[
                    const SizedBox(height: 4),
                    Text(
                      resellerGroup,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withOpacity(.72),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(width: 8),

            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  Navigator.pop(context);
                },
                borderRadius: BorderRadius.circular(12),
                child: Ink(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildMenuSurface({required List<Widget> children}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFEDE8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.018),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _buildDrawerItem({
    IconData? icon,
    FaIconData? faIcon,
    String? assetPath,
    required String title,
    required Color iconColor,
    required Color iconBackground,
    Color? titleColor,
    Color? arrowColor,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: EdgeInsets.all(assetPath != null ? 7 : 0),
                child: faIcon != null
                    ? FaIcon(faIcon, size: 17, color: iconColor)
                    : icon != null
                    ? Icon(icon, size: 17, color: iconColor)
                    : Image.asset(
                        assetPath!,
                        color: iconColor,
                        fit: BoxFit.contain,
                      ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: titleColor ?? const Color(0xFF514A57),
                  ),
                ),
              ),

              if (trailing != null) ...[trailing, const SizedBox(width: 7)],

              Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: arrowColor ?? const Color(0xFFB5AEBB),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _divider() {
    return const Padding(
      padding: EdgeInsets.only(left: 55, right: 10),
      child: Divider(height: 1, thickness: 1, color: Color(0xFFF1EDF3)),
    );
  }

  String _supportTitle() {
    final translated = languagesController.tr('CONTACT_SUPPORT');
    return translated == 'CONTACT_SUPPORT'
        ? languagesController.tr('CONTACTUS')
        : translated;
  }

  // Matches the sign-in screen's Support + Social buttons and actions.
  Widget _buildSupportArea(BuildContext context) {
    const borderColor = Color(0xFFE4EAF2);
    final compact = MediaQuery.of(context).size.width < 370;

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 44,
            child: OutlinedButton(
              onPressed: () => SupportContactsSheet.show(
                context,
                languageCode: languagesController.selectedlan.value,
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryColor,
                backgroundColor: Colors.white,
                side: const BorderSide(color: borderColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
                padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.support_agent_rounded, size: 19),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _supportTitle(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (!compact)
                    const Icon(Icons.arrow_forward_ios_rounded, size: 12),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: languagesController.tr('FIND_US_ON'),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              onTap: () => AppSocialLinksSheet.show(context),
              borderRadius: BorderRadius.circular(13),
              child: Container(
                height: 44,
                width: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: borderColor),
                ),
                child: Image.asset(
                  'assets/icons/social-media.png',
                  width: 22,
                  height: 22,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.public_rounded,
                    color: AppColors.primaryColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _openPage(BuildContext context, Widget page) {
    Navigator.pop(context);

    Future.delayed(const Duration(milliseconds: 100), () {
      mypagecontroller.changePage(page, isMainPage: false);
    });
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFECEC),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.logout_rounded,
                    color: Color(0xFFE24B4A),
                    size: 28,
                  ),
                ),

                const SizedBox(height: 15),

                KText(
                  text: languagesController.tr("DO_YOU_WANT_TO_LOG_OUT"),
                  color: const Color(0xFF302A35),
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),

                const SizedBox(height: 20),

                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: GestureDetector(
                        onTap: () async {
                          final FcmDeviceTokenController fcmController =
                              Get.find<FcmDeviceTokenController>();

                          // STEP 1: Disable FCM token before logout
                          final bool tokenDisabled = await fcmController
                              .disableTokenBeforeLogout();

                          // STEP 2: Check backend response
                          if (!tokenDisabled) {
                            debugPrint(
                              "❌ FCM token disable failed. Logout cancelled.",
                            );

                            Get.snackbar(
                              "Logout Failed",
                              "Unable to disable device notifications. Please try again.",
                              snackPosition: SnackPosition.BOTTOM,
                            );

                            return;
                          }

                          debugPrint("✅ FCM token disabled successfully.");

                          // STEP 3: Clear login credentials
                          signInController.usernameController.clear();
                          signInController.passwordController.clear();

                          // STEP 4: Remove user authentication token
                          await box.remove("userToken");

                          debugPrint("✅ User token removed.");

                          // STEP 5: Close logout dialog
                          if (!dialogContext.mounted) return;

                          Navigator.pop(dialogContext);

                          // STEP 6: Navigate to sign in
                          mypagecontroller.changePage(
                            Homepages(),
                            isMainPage: false,
                          );

                          Get.to(() => const SignInScreen());
                        },

                        child: Container(
                          height: 46,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE24B4A),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: KText(
                            text: languagesController.tr("YES_IAMGOING_OUT"),
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.pop(dialogContext),
                        child: Container(
                          height: 46,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF5F3F7),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: KText(
                            text: languagesController.tr("CANCEL"),
                            color: const Color(0xFF706977),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openWhatsApp() async {
    final contact = AppString.phoneNUmber1;

    final androidUrl =
        "whatsapp://send?phone=$contact&text=Hi, I need some help";

    final iosUrl = "https://wa.me/$contact?text=${Uri.parse('')}";

    try {
      if (Platform.isIOS) {
        await launchUrl(Uri.parse(iosUrl));
      } else {
        await launchUrl(Uri.parse(androidUrl));
      }
    } on Exception {
      print("not found");
    }
  }
}
