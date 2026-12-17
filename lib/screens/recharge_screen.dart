import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:afghannet/controllers/drawer_controller.dart';
import 'package:afghannet/widgets/bottomsheet.dart';
import 'package:afghannet/widgets/drawer.dart';
import 'package:lottie/lottie.dart';
import 'package:afghannet/controllers/bundle_controller.dart';
import 'package:afghannet/models/bundle_model.dart';
import 'package:afghannet/controllers/confirm_pin_controller.dart';
import 'package:afghannet/global_controller/languages_controller.dart';
import 'package:afghannet/helpers/price.dart';
import 'package:afghannet/utils/colors.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:afghannet/widgets/menuiconwidget.dart';
import 'package:afghannet/widgets/number_textfield.dart';
import '../controllers/service_controller.dart';
import '../global_controller/font_controller.dart';
import '../global_controller/page_controller.dart';
import '../pages/homepages.dart';
import '../widgets/custom_text.dart';
import 'country_selection.dart';

class RechargeScreen extends StatefulWidget {
  const RechargeScreen({super.key, required this.enableOperatorLookup});

  final bool enableOperatorLookup;

  @override
  State<RechargeScreen> createState() => _RechargeScreenState();
}

class _RechargeScreenState extends State<RechargeScreen> {
  LanguagesController languagesController = Get.put(LanguagesController());
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  void initializeDuration() {
    duration = [
      {"Name": languagesController.tr("All"), "Value": ""},
      {"Name": languagesController.tr("UNLIMITED"), "Value": "unlimited"},
      {"Name": languagesController.tr("MONTHLY"), "Value": "monthly"},
      {"Name": languagesController.tr("WEEKLY"), "Value": "weekly"},
      {"Name": languagesController.tr("DAILY"), "Value": "daily"},
      {"Name": languagesController.tr("HOURLY"), "Value": "hourly"},
      {"Name": languagesController.tr("NIGHTLY"), "Value": "nightly"},
    ];
  }

  int get _maximumPhoneLength {
    final dynamic storedLength = box.read("maxlength");

    return int.tryParse(storedLength?.toString() ?? "") ?? 0;
  }

  int selectedIndex = -1;
  int duration_selectedIndex = 0;

  List<Map<String, String>> duration = [];

  String search = "";
  String inputNumber = "";

  bool isOperatorLookupConfirmed = false;

  Timer? _lookupDebounce;

  // Keep the first-page inquiry response while additional pages load.
  BundleModel? _noticeResponse;
  String? _noticeNumber;
  int _noticeRequest = 0;

  String? originalCompanyId;
  String? detectedCompanyId;
  bool get isOperatorLookupEnabled {
    final dynamic storedValue = box.read("enable_operator_lookup");

    if (storedValue is bool) {
      return storedValue;
    }

    if (storedValue is int) {
      return storedValue == 1;
    }

    final String normalizedValue =
        storedValue?.toString().trim().toLowerCase() ?? "";

    if (normalizedValue == "true" ||
        normalizedValue == "1" ||
        normalizedValue == "yes") {
      return true;
    }

    if (normalizedValue == "false" ||
        normalizedValue == "0" ||
        normalizedValue == "no") {
      return false;
    }

    return widget.enableOperatorLookup;
  }

  final box = GetStorage();

  final confirmPinController = Get.find<ConfirmPinController>();

  final ScrollController scrollController = ScrollController();

  final serviceController = Get.find<ServiceController>();
  final bundleController = Get.find<BundleController>();
  MyDrawerController drawerController = Get.put(MyDrawerController());

  bool get _hasCompletePhoneNumber =>
      _maximumPhoneLength > 0 && inputNumber.length == _maximumPhoneLength;

  /// Bottom-scroll loads the next page for whichever API is active.
  void _onScroll() {
    if (!mounted || !scrollController.hasClients) return;
    if (scrollController.position.extentAfter > 200) return;
    if (bundleController.isFetching || !bundleController.hasMore.value) return;

    // Do not append normal bundles while a full-number lookup is pending.
    if (isOperatorLookupEnabled &&
        _hasCompletePhoneNumber &&
        (!bundleController.isLookupMode ||
            bundleController.activeLookupNumber != inputNumber)) {
      return;
    }

    unawaited(bundleController.loadMoreBundles());
  }

  /// Pull-to-refresh always restarts at page 1 (not load-more).
  Future<void> _onPullToRefresh() async {
    if (isOperatorLookupEnabled && _hasCompletePhoneNumber) {
      await _fetchLookupWithNotice(inputNumber);
      if (!mounted ||
          confirmPinController.numberController.text.trim() != inputNumber) {
        return;
      }
      _updateDetectedOperator();
    } else {
      _clearInquiryNotice();
      await bundleController.fetchallbundles(reset: true);
    }
  }

  void _updateDetectedOperator() {
    if (!mounted) return;
    final String? companyId = bundleController.finalList.isEmpty
        ? null
        : bundleController.finalList.first.service?.company?.id?.toString();
    setState(() {
      detectedCompanyId = companyId;
      isOperatorLookupConfirmed = companyId != null;
    });
  }

  Future<void> _loadNormalBundles({Object? companyId}) async {
    if (companyId != null) await box.write('company_id', companyId);
    await bundleController.fetchallbundles(reset: true);
  }

  void _onTextChanged() {
    if (!mounted) return;

    final String number = confirmPinController.numberController.text.trim();

    final int requiredLength = _maximumPhoneLength;

    final services =
        serviceController.allserviceslist.value.data?.services ?? [];

    String? matchedOriginalCompanyId;

    // Prefix অনুযায়ী original operator detect
    for (final service in services) {
      final companyCodes = service.company?.companycodes ?? [];

      for (final code in companyCodes) {
        final String reservedDigit =
            code.reservedDigit?.toString().trim() ?? "";

        if (reservedDigit.isEmpty) {
          continue;
        }

        final String normalizedNumber = number.startsWith("0")
            ? number.substring(1)
            : number;

        final String normalizedReservedDigit = reservedDigit.startsWith("0")
            ? reservedDigit.substring(1)
            : reservedDigit;

        final bool prefixMatched =
            number.startsWith(reservedDigit) ||
            normalizedNumber.startsWith(normalizedReservedDigit);

        if (prefixMatched) {
          matchedOriginalCompanyId = service.companyId?.toString();

          break;
        }
      }

      if (matchedOriginalCompanyId != null) {
        break;
      }
    }

    _lookupDebounce?.cancel();
    _clearInquiryNotice();

    setState(() {
      inputNumber = number;
      originalCompanyId = matchedOriginalCompanyId;

      // নতুন number typing শুরু হলে পুরোনো lookup result reset
      detectedCompanyId = null;
      isOperatorLookupConfirmed = false;
    });

    print("Original company id: $originalCompanyId");

    if (!isOperatorLookupEnabled) {
      _handleNormalNumber(number);
      return;
    }

    // A changed number invalidates any in-flight/previous lookup results.
    final bool previousLookup = bundleController.isLookupMode;
    if (previousLookup) {
      bundleController.resetBundles();
    }

    if (number.isEmpty) {
      setState(() {
        originalCompanyId = null;
        detectedCompanyId = null;
        isOperatorLookupConfirmed = false;
        selectedIndex = -1;
      });
      unawaited(_loadNormalBundles(companyId: ''));
      return;
    }

    // Do not look up the operator until the phone number is complete.
    if (requiredLength <= 0 || number.length != requiredLength) {
      if (previousLookup) {
        unawaited(_loadNormalBundles());
      }
      debugPrint('Waiting for full number: ${number.length}/$requiredLength');
      return;
    }

    // Debounce a full-number lookup. The controller ignores stale API replies.
    _lookupDebounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      final String requestedNumber = confirmPinController.numberController.text
          .trim();
      if (requestedNumber.length != requiredLength) return;

      await _fetchLookupWithNotice(requestedNumber);
      if (!mounted ||
          confirmPinController.numberController.text.trim() !=
              requestedNumber ||
          !bundleController.isLookupMode ||
          bundleController.activeLookupNumber != requestedNumber) {
        return;
      }

      _updateDetectedOperator();
      final bool isPorted =
          isOperatorLookupConfirmed &&
          originalCompanyId != null &&
          detectedCompanyId != null &&
          originalCompanyId != detectedCompanyId;

      debugPrint(
        'Full number lookup completed. '
        'Original: $originalCompanyId; Detected: $detectedCompanyId; '
        'Ported: $isPorted',
      );
    });
  }

  void _handleNormalNumber(String number) {
    _lookupDebounce?.cancel();

    if (number.isEmpty) {
      selectedIndex = -1;
      unawaited(_loadNormalBundles(companyId: ''));

      return;
    }

    if (number.length != 3 && number.length != 4) {
      return;
    }

    final services =
        serviceController.allserviceslist.value.data?.services ?? [];

    bool matchFound = false;

    for (final service in services) {
      final companyCodes = service.company?.companycodes ?? [];

      for (final code in companyCodes) {
        final String reservedDigit = code.reservedDigit?.toString() ?? "";

        print(
          "Checking reservedDigit: "
          "$reservedDigit",
        );

        if (reservedDigit == number) {
          unawaited(_loadNormalBundles(companyId: service.companyId));

          print(
            "Matched company_id: "
            "${service.companyId} "
            "with input: $number",
          );

          matchFound = true;
          break;
        }
      }

      if (matchFound) {
        break;
      }
    }

    if (!matchFound) {
      print(
        "No company matched for input: "
        "$number",
      );
    }
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFFBF9FD),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );

    bundleController.resetBundles();
    serviceController.fetchservices();
    confirmPinController.pinController.clear();
    confirmPinController.numberController.clear();
    unawaited(_loadNormalBundles(companyId: ''));

    confirmPinController.numberController.addListener(_onTextChanged);
    initializeDuration();

    scrollController.addListener(_onScroll);
    // WidgetsBinding.instance.addPostFrameCallback((_) {
    //   if (mounted) FocusScope.of(context).requestFocus(_focusNode);
    // });
  }

  @override
  void dispose() {
    _lookupDebounce?.cancel();
    confirmPinController.numberController.removeListener(_onTextChanged);
    scrollController.removeListener(_onScroll);
    scrollController.dispose();

    super.dispose();
  }

  // Only show notices for the current phone number's latest successful lookup.
  void _clearInquiryNotice() {
    _noticeRequest++;
    _noticeNumber = null;
    _noticeResponse = null;
  }

  Future<void> _fetchLookupWithNotice(String number) async {
    final String requestedNumber = number.trim();
    final int requestId = ++_noticeRequest;
    final BundleModel previousResponse = bundleController.allbundleslist.value;

    _noticeNumber = null;
    _noticeResponse = null;

    await bundleController.fetchlookupbundles(requestedNumber, reset: true);

    if (!mounted ||
        requestId != _noticeRequest ||
        confirmPinController.numberController.text.trim() != requestedNumber ||
        !bundleController.isLookupMode ||
        bundleController.activeLookupNumber != requestedNumber ||
        bundleController.hasError.value) {
      return;
    }

    final BundleModel response = bundleController.allbundleslist.value;
    if (identical(previousResponse, response)) return;

    setState(() {
      _noticeNumber = requestedNumber;
      _noticeResponse = response;
    });
  }

  // AfghanNet BundleModel already provides Payload.packageInquiry.
  PackageInquiry? _getPackageInquiry(BundleModel? response) {
    return response?.payload?.packageInquiry;
  }

  String? _inquiryMessage(PackageInquiry? inquiry, String name) {
    if (inquiry == null) return null;

    String? message;
    switch (name) {
      case 'messageEn':
        message = inquiry.messageEn;
        break;
      case 'messageFa':
        message = inquiry.messageFa;
        break;
      case 'messageTr':
        message = inquiry.messageTr;
        break;
      case 'message':
        message = inquiry.message;
        break;
    }
    final text = message?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  Map<String, String> _currentPackageInquiryMessages({
    bool includeResponseFallback = false,
  }) {
    if (!isOperatorLookupEnabled ||
        !_hasCompletePhoneNumber ||
        _noticeResponse == null ||
        _noticeNumber != inputNumber ||
        _noticeNumber != confirmPinController.numberController.text.trim() ||
        !bundleController.isLookupMode ||
        bundleController.activeLookupNumber != _noticeNumber) {
      return {};
    }

    final PackageInquiry? inquiry = _getPackageInquiry(_noticeResponse);
    if (inquiry == null) return {};

    final rawMessages = <String, String?>{
      'EN':
          _inquiryMessage(inquiry, 'messageEn') ??
          _inquiryMessage(inquiry, 'message'),
      'FA': _inquiryMessage(inquiry, 'messageFa'),
      'TR': _inquiryMessage(inquiry, 'messageTr'),
    };

    return {
      for (final entry in rawMessages.entries)
        if (entry.value != null && entry.value!.isNotEmpty)
          entry.key: entry.value!,
    };
  }

  Widget _buildInquiryLanguageRow(String code, String message) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F8FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE6EAF7)),
      ),
      child: Row(
        textDirection: TextDirection.ltr,
        children: [
          Container(
            width: 35,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primaryColor.withOpacity(.10),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              code,
              style: const TextStyle(
                color: AppColors.primaryColor,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(width: 1, height: 24, color: const Color(0xFFE0E5F2)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              textDirection: code == 'FA'
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              textAlign: code == 'FA' ? TextAlign.right : TextAlign.left,
              style: const TextStyle(
                color: Color(0xFF332D38),
                fontSize: 12,
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPackageInquiryNoticeCard(Map<String, String> messages) {
    return Container(
      margin: const EdgeInsets.fromLTRB(5, 8, 5, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEDE8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: AppColors.primaryColor,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Package inquiry notice',
                  style: TextStyle(
                    color: Color(0xFF332D38),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          for (final entry in messages.entries)
            _buildInquiryLanguageRow(entry.key, entry.value),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Mypagecontroller mypagecontroller = Get.find();
    var screenHeight = MediaQuery.of(context).size.height;
    var screenWidth = MediaQuery.of(context).size.width;
    return SafeArea(
      bottom: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFFBF9FD),
        key: _scaffoldKey,
        body: Container(
          height: screenHeight,
          width: screenWidth,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBF9FD),
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.primaryColor.withOpacity(.05),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          mypagecontroller.goBack();
                          confirmPinController.numberController.clear();
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Ink(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFEDE8F0)),
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 17,
                            color: Color(0xFF4C4652),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: KText(
                        text:
                            " ${box.read("countryName")} ${box.read("catName")}",
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: const Color(0xFF2E2833),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                child: Container(
                  width: screenWidth,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFEDE8F0)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(.02),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(13),
                  child: Column(
                    children: [
                      // ── Phone number field ──────────────────────────────────────
                      Obx(
                        () => CustomTextField(
                          confirmPinController:
                              confirmPinController.numberController,
                          languageData: languagesController.tr(
                            "ENTER_PHONE_NUMBER",
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      Container(
                        height: 62,
                        color: Colors.transparent,
                        width: screenWidth,
                        child: Obx(() {
                          // Check if the allserviceslist is not null and contains data
                          final services =
                              serviceController
                                  .allserviceslist
                                  .value
                                  .data
                                  ?.services ??
                              [];

                          final bool isFullNumber =
                              _maximumPhoneLength > 0 &&
                              inputNumber.length == _maximumPhoneLength;

                          final filteredServices = inputNumber.isEmpty
                              ? services
                              : isOperatorLookupEnabled
                              ? services.where((service) {
                                  final String currentCompanyId =
                                      service.companyId?.toString() ?? "";

                                  final bool isOriginal =
                                      originalCompanyId != null &&
                                      currentCompanyId == originalCompanyId;

                                  final bool isDetected =
                                      isFullNumber &&
                                      isOperatorLookupConfirmed &&
                                      detectedCompanyId != null &&
                                      currentCompanyId == detectedCompanyId;

                                  return isOriginal || isDetected;
                                }).toList()
                              : services.where((service) {
                                  return service.company?.companycodes?.any((
                                        code,
                                      ) {
                                        final String reservedDigit =
                                            code.reservedDigit?.toString() ??
                                            "";

                                        return reservedDigit.isNotEmpty &&
                                            inputNumber.startsWith(
                                              reservedDigit,
                                            );
                                      }) ??
                                      false;
                                }).toList();

                          return serviceController.isLoading.value == false
                              ? Center(
                                  child: ListView.separated(
                                    shrinkWrap: true,
                                    separatorBuilder: (context, index) {
                                      return SizedBox(width: 5);
                                    },
                                    scrollDirection: Axis.horizontal,
                                    itemCount: filteredServices.length,
                                    itemBuilder: (context, index) {
                                      final data = filteredServices[index];

                                      final String currentCompanyId =
                                          data.companyId?.toString() ?? "";

                                      final bool isDetectedOperator =
                                          isOperatorLookupEnabled &&
                                          isOperatorLookupConfirmed &&
                                          inputNumber.length ==
                                              _maximumPhoneLength &&
                                          detectedCompanyId != null &&
                                          currentCompanyId == detectedCompanyId;
                                      final bool isPorted =
                                          isOperatorLookupConfirmed &&
                                          inputNumber.length ==
                                              _maximumPhoneLength &&
                                          originalCompanyId != null &&
                                          detectedCompanyId != null &&
                                          originalCompanyId !=
                                              detectedCompanyId;

                                      final bool showPortedBadge =
                                          isDetectedOperator && isPorted;
                                      final bool isSelected =
                                          isOperatorLookupEnabled &&
                                              isOperatorLookupConfirmed &&
                                              inputNumber.length ==
                                                  _maximumPhoneLength
                                          ? isDetectedOperator
                                          : selectedIndex == index;

                                      return GestureDetector(
                                        onTap: () async {
                                          final bool isFullNumber =
                                              _maximumPhoneLength > 0 &&
                                              inputNumber.length ==
                                                  _maximumPhoneLength;

                                          final bool
                                          shouldLockOperatorSelection =
                                              isOperatorLookupEnabled &&
                                              isFullNumber &&
                                              isOperatorLookupConfirmed;

                                          if (shouldLockOperatorSelection) {
                                            return;
                                          }

                                          _clearInquiryNotice();
                                          setState(() {
                                            selectedIndex = index;
                                          });
                                          await _loadNormalBundles(
                                            companyId: data.companyId,
                                          );
                                        },
                                        child: SizedBox(
                                          width: showPortedBadge ? 67 : 52,
                                          height: 62,
                                          child: Stack(
                                            clipBehavior: Clip.none,
                                            children: [
                                              Positioned(
                                                left: 1,
                                                bottom: 1,
                                                child: Container(
                                                  height: 50,
                                                  width: 50,
                                                  decoration: BoxDecoration(
                                                    color: isSelected
                                                        ? AppColors.primaryColor
                                                              .withOpacity(.08)
                                                        : const Color(
                                                            0xFFFAF8FC,
                                                          ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                    border: Border.all(
                                                      color: showPortedBadge
                                                          ? Colors.orange
                                                          : isSelected
                                                          ? AppColors
                                                                .primaryColor
                                                                .withOpacity(
                                                                  .28,
                                                                )
                                                          : const Color(
                                                              0xFFEDE8F0,
                                                            ),
                                                      width: showPortedBadge
                                                          ? 1.4
                                                          : 1,
                                                    ),
                                                  ),
                                                  padding: const EdgeInsets.all(
                                                    6,
                                                  ),
                                                  child: CachedNetworkImage(
                                                    imageUrl:
                                                        data
                                                            .company
                                                            ?.companyLogo ??
                                                        "",
                                                    fit: BoxFit.contain,
                                                    placeholder: (_, __) {
                                                      return const Center(
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 1,
                                                            ),
                                                      );
                                                    },
                                                    errorWidget: (_, __, ___) {
                                                      return const Icon(
                                                        Icons.error_outline,
                                                        size: 20,
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ),

                                              if (showPortedBadge)
                                                Positioned(
                                                  right: 0,
                                                  top: 0,
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 4,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.orange,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            5,
                                                          ),
                                                      border: Border.all(
                                                        color: Colors.white,
                                                        width: 1,
                                                      ),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: Colors.black
                                                              .withOpacity(
                                                                0.12,
                                                              ),
                                                          blurRadius: 3,
                                                          offset: const Offset(
                                                            0,
                                                            1,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    child: const Text(
                                                      "PORTED",
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 7,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        letterSpacing: 0.2,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                )
                              : Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.grey,
                                    strokeWidth: 1.0,
                                  ),
                                );
                        }),
                      ),

                      const SizedBox(height: 12),

                      // ── Duration chips ──────────────────────────────────────────
                      SizedBox(
                        height: 34,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: duration.length,
                          itemBuilder: (context, index) {
                            final isSelected = duration_selectedIndex == index;

                            return GestureDetector(
                              onTap: () async {
                                _clearInquiryNotice();
                                setState(() => duration_selectedIndex = index);
                                await box.write(
                                  'validity_type',
                                  duration[index]['Value'],
                                );
                                await _onPullToRefresh();
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primaryColor
                                      : const Color(0xFFFAF8FC),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primaryColor
                                        : const Color(0xFFEDE8F0),
                                    width: 1,
                                  ),
                                ),
                                child: Center(
                                  child: KText(
                                    text: languagesController.tr(
                                      duration[index]["Name"]!,
                                    ),
                                    fontSize: screenWidth * 0.030,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.grey.shade600,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(0.0),
                      child: Obx(() {
                        final inquiryMessages =
                            _currentPackageInquiryMessages();
                        final showInquiryNotice = inquiryMessages.isNotEmpty;
                        final emptyInquiryMessages =
                            _currentPackageInquiryMessages(
                              includeResponseFallback: true,
                            );
                        return bundleController.finalList.isNotEmpty
                            ? RefreshIndicator(
                                onRefresh: _onPullToRefresh,
                                child: ListView.builder(
                                  padding: EdgeInsets.all(0),
                                  physics: AlwaysScrollableScrollPhysics(),
                                  controller: scrollController,
                                  itemCount:
                                      bundleController.finalList.length +
                                      (showInquiryNotice ? 1 : 0) +
                                      (bundleController.isFetching ? 1 : 0),
                                  itemBuilder: (context, index) {
                                    if (showInquiryNotice &&
                                        index ==
                                            bundleController.finalList.length) {
                                      return _buildPackageInquiryNoticeCard(
                                        inquiryMessages,
                                      );
                                    }
                                    if (index >=
                                        bundleController.finalList.length) {
                                      return const Padding(
                                        padding: EdgeInsets.all(16),
                                        child: Center(
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      );
                                    }
                                    final data =
                                        bundleController.finalList[index];
                                    return GestureDetector(
                                      onTap: () {
                                        if (confirmPinController
                                            .numberController
                                            .text
                                            .isEmpty) {
                                          Fluttertoast.showToast(
                                            msg: languagesController.tr(
                                              "ENTER_PHONE_NUMBER",
                                            ),
                                            toastLength: Toast.LENGTH_SHORT,
                                            gravity: ToastGravity.BOTTOM,
                                            timeInSecForIosWeb: 1,
                                            backgroundColor: Colors.black,
                                            textColor: Colors.white,
                                            fontSize: 16.0,
                                          );
                                        } else {
                                          if (box.read("permission") == "no" ||
                                              confirmPinController
                                                      .numberController
                                                      .text
                                                      .length
                                                      .toString() !=
                                                  box
                                                      .read("maxlength")
                                                      .toString()) {
                                            Fluttertoast.showToast(
                                              msg: languagesController.tr(
                                                "ENTER_CORRECT_NUMBER",
                                              ),
                                              toastLength: Toast.LENGTH_SHORT,
                                              gravity: ToastGravity.BOTTOM,
                                              timeInSecForIosWeb: 1,
                                              backgroundColor: Colors.black,
                                              textColor: Colors.white,
                                              fontSize: 16.0,
                                            );
                                            // Stop further execution if permission is "no"
                                          } else {
                                            box.write(
                                              "bundleID",
                                              data.id.toString(),
                                            );

                                            showDialog(
                                              context: context,
                                              builder: (context) {
                                                return AlertDialog(
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          24,
                                                        ),
                                                  ),
                                                  contentPadding:
                                                      EdgeInsets.zero,
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  content: StatefulBuilder(
                                                    builder: (context, setState) {
                                                      return Container(
                                                        decoration: BoxDecoration(
                                                          color: const Color(
                                                            0xFFFBF9FD,
                                                          ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                24,
                                                              ),
                                                          border: Border.all(
                                                            color: const Color(
                                                              0xFFEDE8F0,
                                                            ),
                                                          ),
                                                          boxShadow: [
                                                            BoxShadow(
                                                              color: Colors
                                                                  .black
                                                                  .withOpacity(
                                                                    .12,
                                                                  ),
                                                              blurRadius: 24,
                                                              offset:
                                                                  const Offset(
                                                                    0,
                                                                    10,
                                                                  ),
                                                            ),
                                                          ],
                                                        ),
                                                        height: 480,
                                                        width: screenWidth,
                                                        child: ClipRRect(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                24,
                                                              ),
                                                          child: Obx(
                                                            () =>
                                                                confirmPinController
                                                                        .isLoading
                                                                        .value ==
                                                                    false
                                                                ? ListView(
                                                                    padding:
                                                                        const EdgeInsets.all(
                                                                          18,
                                                                        ),
                                                                    children: [
                                                                      // Header Section with Company Logo & Info
                                                                      Container(
                                                                        padding:
                                                                            const EdgeInsets.all(
                                                                              15,
                                                                            ),
                                                                        decoration: BoxDecoration(
                                                                          gradient: LinearGradient(
                                                                            colors: [
                                                                              AppColors.primaryColor.withOpacity(
                                                                                0.1,
                                                                              ),
                                                                              AppColors.primaryColor.withOpacity(
                                                                                0.05,
                                                                              ),
                                                                            ],
                                                                          ),
                                                                          borderRadius: BorderRadius.circular(
                                                                            14,
                                                                          ),
                                                                          border: Border.all(
                                                                            color: AppColors.primaryColor.withOpacity(
                                                                              0.2,
                                                                            ),
                                                                            width:
                                                                                1.5,
                                                                          ),
                                                                        ),
                                                                        child: Row(
                                                                          children: [
                                                                            // Company Logo
                                                                            Container(
                                                                              height: 50,
                                                                              width: 50,
                                                                              padding: EdgeInsets.all(
                                                                                8,
                                                                              ),
                                                                              decoration: BoxDecoration(
                                                                                color: Colors.white,
                                                                                shape: BoxShape.circle,
                                                                                boxShadow: [
                                                                                  BoxShadow(
                                                                                    color: Colors.black.withOpacity(
                                                                                      0.1,
                                                                                    ),
                                                                                    blurRadius: 10,
                                                                                    offset: Offset(
                                                                                      0,
                                                                                      4,
                                                                                    ),
                                                                                  ),
                                                                                ],
                                                                              ),
                                                                              child: ClipOval(
                                                                                child: CachedNetworkImage(
                                                                                  imageUrl: data.service!.company!.companyLogo.toString(),
                                                                                  fit: BoxFit.cover,
                                                                                  errorWidget:
                                                                                      (
                                                                                        context,
                                                                                        url,
                                                                                        error,
                                                                                      ) => Icon(
                                                                                        Icons.business,
                                                                                        color: Colors.grey.shade400,
                                                                                        size: 30,
                                                                                      ),
                                                                                ),
                                                                              ),
                                                                            ),
                                                                            SizedBox(
                                                                              width: 16,
                                                                            ),

                                                                            // Company Details
                                                                            Expanded(
                                                                              child: Column(
                                                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                                                children: [
                                                                                  // Bundle Title
                                                                                  Text(
                                                                                    data.bundleTitle.toString(),
                                                                                    style: TextStyle(
                                                                                      fontSize: 13,
                                                                                      fontWeight: FontWeight.bold,
                                                                                      color: Colors.grey.shade800,
                                                                                    ),
                                                                                    maxLines: 1,
                                                                                    overflow: TextOverflow.ellipsis,
                                                                                  ),
                                                                                  SizedBox(
                                                                                    height: 8,
                                                                                  ),

                                                                                  // Validity Badge
                                                                                  Container(
                                                                                    padding: EdgeInsets.symmetric(
                                                                                      horizontal: 12,
                                                                                      vertical: 4,
                                                                                    ),
                                                                                    decoration: BoxDecoration(
                                                                                      color:
                                                                                          Color(
                                                                                            0xff826AF9,
                                                                                          ).withOpacity(
                                                                                            0.15,
                                                                                          ),
                                                                                      borderRadius: BorderRadius.circular(
                                                                                        8,
                                                                                      ),
                                                                                    ),
                                                                                    child: Text(
                                                                                      data.validityType.toString() ==
                                                                                              "unlimited"
                                                                                          ? languagesController.tr(
                                                                                              "UNLIMITED",
                                                                                            )
                                                                                          : data.validityType.toString() ==
                                                                                                "monthly"
                                                                                          ? languagesController.tr(
                                                                                              "MONTHLY",
                                                                                            )
                                                                                          : data.validityType.toString() ==
                                                                                                "weekly"
                                                                                          ? languagesController.tr(
                                                                                              "WEEKLY",
                                                                                            )
                                                                                          : data.validityType.toString() ==
                                                                                                "daily"
                                                                                          ? languagesController.tr(
                                                                                              "DAILY",
                                                                                            )
                                                                                          : data.validityType.toString() ==
                                                                                                "hourly"
                                                                                          ? languagesController.tr(
                                                                                              "HOURLY",
                                                                                            )
                                                                                          : data.validityType.toString() ==
                                                                                                "nightly"
                                                                                          ? languagesController.tr(
                                                                                              "NIGHTLY",
                                                                                            )
                                                                                          : "",
                                                                                      style: TextStyle(
                                                                                        color: Color(
                                                                                          0xff826AF9,
                                                                                        ),
                                                                                        fontSize: 11,
                                                                                        fontWeight: FontWeight.w600,
                                                                                      ),
                                                                                    ),
                                                                                  ),
                                                                                ],
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      ),

                                                                      SizedBox(
                                                                        height:
                                                                            8,
                                                                      ),

                                                                      // Pricing Section
                                                                      Container(
                                                                        padding:
                                                                            const EdgeInsets.all(
                                                                              14,
                                                                            ),
                                                                        decoration: BoxDecoration(
                                                                          color:
                                                                              Colors.white,
                                                                          borderRadius: BorderRadius.circular(
                                                                            14,
                                                                          ),
                                                                          border: Border.all(
                                                                            color:
                                                                                Colors.grey.shade200,
                                                                            width:
                                                                                1.5,
                                                                          ),
                                                                          boxShadow: [
                                                                            BoxShadow(
                                                                              color: Colors.black.withOpacity(
                                                                                0.04,
                                                                              ),
                                                                              blurRadius: 10,
                                                                              offset: Offset(
                                                                                0,
                                                                                4,
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                        child: Column(
                                                                          children: [
                                                                            // Buy Price
                                                                            Row(
                                                                              children: [
                                                                                Container(
                                                                                  padding: EdgeInsets.all(
                                                                                    8,
                                                                                  ),
                                                                                  decoration: BoxDecoration(
                                                                                    color: AppColors.primaryColor.withOpacity(
                                                                                      0.1,
                                                                                    ),
                                                                                    borderRadius: BorderRadius.circular(
                                                                                      10,
                                                                                    ),
                                                                                  ),
                                                                                  child: Icon(
                                                                                    Icons.shopping_bag_outlined,
                                                                                    color: AppColors.primaryColor,
                                                                                    size: 18,
                                                                                  ),
                                                                                ),
                                                                                SizedBox(
                                                                                  width: 12,
                                                                                ),
                                                                                Text(
                                                                                  languagesController.tr(
                                                                                    "BUY",
                                                                                  ),
                                                                                  style: TextStyle(
                                                                                    color: Colors.grey.shade600,
                                                                                    fontSize: 13,
                                                                                    fontWeight: FontWeight.w600,
                                                                                  ),
                                                                                ),
                                                                                Spacer(),
                                                                                PriceTextView(
                                                                                  price: data.buyingPrice.toString(),
                                                                                  textStyle: TextStyle(
                                                                                    color: Colors.black87,
                                                                                    fontSize: 15,
                                                                                    fontWeight: FontWeight.bold,
                                                                                  ),
                                                                                ),
                                                                                SizedBox(
                                                                                  width: 4,
                                                                                ),
                                                                                Text(
                                                                                  box.read(
                                                                                    "currency_code",
                                                                                  ),
                                                                                  style: TextStyle(
                                                                                    fontSize: 12,
                                                                                    fontWeight: FontWeight.w600,
                                                                                    color: Colors.grey.shade600,
                                                                                  ),
                                                                                ),
                                                                              ],
                                                                            ),

                                                                            Padding(
                                                                              padding: EdgeInsets.symmetric(
                                                                                vertical: 12,
                                                                              ),
                                                                              child: Divider(
                                                                                height: 1,
                                                                                thickness: 1.5,
                                                                                color: Colors.grey.shade200,
                                                                              ),
                                                                            ),

                                                                            // Sell Price
                                                                            Row(
                                                                              children: [
                                                                                Container(
                                                                                  padding: EdgeInsets.all(
                                                                                    8,
                                                                                  ),
                                                                                  decoration: BoxDecoration(
                                                                                    color: Colors.green.shade50,
                                                                                    borderRadius: BorderRadius.circular(
                                                                                      10,
                                                                                    ),
                                                                                  ),
                                                                                  child: Icon(
                                                                                    Icons.sell_outlined,
                                                                                    color: Colors.green.shade600,
                                                                                    size: 18,
                                                                                  ),
                                                                                ),
                                                                                SizedBox(
                                                                                  width: 12,
                                                                                ),
                                                                                Text(
                                                                                  languagesController.tr(
                                                                                    "SELL",
                                                                                  ),
                                                                                  style: TextStyle(
                                                                                    color: Colors.grey.shade600,
                                                                                    fontSize: 13,
                                                                                    fontWeight: FontWeight.w600,
                                                                                  ),
                                                                                ),
                                                                                Spacer(),
                                                                                PriceTextView(
                                                                                  price: data.sellingPrice.toString(),
                                                                                  textStyle: TextStyle(
                                                                                    color: Colors.green.shade600,
                                                                                    fontSize: 15,
                                                                                    fontWeight: FontWeight.bold,
                                                                                  ),
                                                                                ),
                                                                                SizedBox(
                                                                                  width: 4,
                                                                                ),
                                                                                Text(
                                                                                  box.read(
                                                                                    "currency_code",
                                                                                  ),
                                                                                  style: TextStyle(
                                                                                    fontSize: 12,
                                                                                    fontWeight: FontWeight.w600,
                                                                                    color: Colors.grey.shade600,
                                                                                  ),
                                                                                ),
                                                                              ],
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      ),

                                                                      SizedBox(
                                                                        height:
                                                                            5,
                                                                      ),

                                                                      // Container(
                                                                      //   padding:
                                                                      //       EdgeInsets.all(
                                                                      //         16,
                                                                      //       ),
                                                                      //   decoration: BoxDecoration(
                                                                      //     color: Colors
                                                                      //         .blue
                                                                      //         .shade50,
                                                                      //     borderRadius: BorderRadius.circular(
                                                                      //       14,
                                                                      //     ),
                                                                      //     border: Border.all(
                                                                      //       color:
                                                                      //           Colors.blue.shade100,
                                                                      //       width:
                                                                      //           1,
                                                                      //     ),
                                                                      //   ),
                                                                      //   child: Row(
                                                                      //     crossAxisAlignment:
                                                                      //         CrossAxisAlignment.start,
                                                                      //     children: [
                                                                      //       Icon(
                                                                      //         Icons.info_outline_rounded,
                                                                      //         color: Colors.blue.shade600,
                                                                      //         size: 20,
                                                                      //       ),
                                                                      //       SizedBox(
                                                                      //         width: 10,
                                                                      //       ),
                                                                      //       Expanded(
                                                                      //         child: Text(
                                                                      //           "If there is any explanation about the package, it will be included in this section...",
                                                                      //           style: TextStyle(
                                                                      //             color: Colors.grey.shade700,
                                                                      //             fontSize: 12,
                                                                      //             height: 1.4,
                                                                      //           ),
                                                                      //         ),
                                                                      //       ),
                                                                      //     ],
                                                                      //   ),
                                                                      // ),

                                                                      // SizedBox(
                                                                      //   height:
                                                                      //       16,
                                                                      // ),

                                                                      // Phone Number Display
                                                                      Container(
                                                                        padding: EdgeInsets.symmetric(
                                                                          horizontal:
                                                                              16,
                                                                          vertical:
                                                                              12,
                                                                        ),
                                                                        decoration: BoxDecoration(
                                                                          color: const Color(
                                                                            0xFFFAF8FC,
                                                                          ),
                                                                          borderRadius: BorderRadius.circular(
                                                                            12,
                                                                          ),
                                                                          border: Border.all(
                                                                            color: const Color(
                                                                              0xFFEDE8F0,
                                                                            ),
                                                                          ),
                                                                        ),
                                                                        child: Row(
                                                                          mainAxisAlignment:
                                                                              MainAxisAlignment.spaceBetween,
                                                                          children: [
                                                                            Text(
                                                                              languagesController.tr(
                                                                                "PHONENUMBER",
                                                                              ),
                                                                              style: TextStyle(
                                                                                color: Colors.grey.shade600,
                                                                                fontSize: 13,
                                                                                fontWeight: FontWeight.w500,
                                                                              ),
                                                                            ),
                                                                            Text(
                                                                              confirmPinController.numberController.text.toString(),
                                                                              style: TextStyle(
                                                                                color: Colors.grey.shade800,
                                                                                fontSize: 14,
                                                                                fontWeight: FontWeight.bold,
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      ),

                                                                      SizedBox(
                                                                        height:
                                                                            5,
                                                                      ),

                                                                      // PIN Input
                                                                      Align(
                                                                        alignment:
                                                                            Alignment.center,
                                                                        child: Container(
                                                                          height:
                                                                              60,
                                                                          width:
                                                                              140,
                                                                          decoration: BoxDecoration(
                                                                            color:
                                                                                Colors.white,
                                                                            border: Border.all(
                                                                              color: AppColors.primaryColor.withOpacity(
                                                                                .22,
                                                                              ),
                                                                            ),
                                                                            borderRadius: BorderRadius.circular(
                                                                              14,
                                                                            ),
                                                                          ),
                                                                          child: Column(
                                                                            mainAxisAlignment:
                                                                                MainAxisAlignment.center,
                                                                            children: [
                                                                              Icon(
                                                                                Icons.lock_outline_rounded,
                                                                                color: AppColors.primaryColor,
                                                                                size: 18,
                                                                              ),
                                                                              SizedBox(
                                                                                height: 4,
                                                                              ),
                                                                              TextField(
                                                                                maxLength: 4,
                                                                                controller: confirmPinController.pinController,
                                                                                keyboardType: TextInputType.phone,
                                                                                textAlign: TextAlign.center,
                                                                                obscureText: true,
                                                                                decoration: InputDecoration(
                                                                                  counterText: '',
                                                                                  hintText: languagesController.tr(
                                                                                    "PIN",
                                                                                  ),
                                                                                  hintStyle: TextStyle(
                                                                                    color: Colors.grey.shade400,
                                                                                    fontSize: 13,
                                                                                  ),
                                                                                  border: InputBorder.none,
                                                                                  isDense: true,
                                                                                  contentPadding: EdgeInsets.zero,
                                                                                ),
                                                                                style: TextStyle(
                                                                                  fontSize: 18,
                                                                                  fontWeight: FontWeight.bold,
                                                                                ),
                                                                              ),
                                                                            ],
                                                                          ),
                                                                        ),
                                                                      ),

                                                                      SizedBox(
                                                                        height:
                                                                            20,
                                                                      ),

                                                                      // Action Buttons
                                                                      Row(
                                                                        children: [
                                                                          Expanded(
                                                                            flex:
                                                                                3,
                                                                            child: GestureDetector(
                                                                              onTap: () async {
                                                                                if (!confirmPinController.isLoading.value) {
                                                                                  if (confirmPinController.pinController.text.isEmpty ||
                                                                                      confirmPinController.pinController.text.length !=
                                                                                          4) {
                                                                                    Fluttertoast.showToast(
                                                                                      msg: languagesController.tr(
                                                                                        "ENTER_YOUR_PIN",
                                                                                      ),
                                                                                      toastLength: Toast.LENGTH_SHORT,
                                                                                      gravity: ToastGravity.BOTTOM,
                                                                                      timeInSecForIosWeb: 1,
                                                                                      backgroundColor: Colors.black,
                                                                                      textColor: Colors.white,
                                                                                      fontSize: 16.0,
                                                                                    );
                                                                                  } else {
                                                                                    await confirmPinController.placeOrder(
                                                                                      context,
                                                                                    );
                                                                                    if (confirmPinController.loadsuccess.value ==
                                                                                        true) {
                                                                                      print(
                                                                                        "recharge Done...........",
                                                                                      );
                                                                                    }
                                                                                  }
                                                                                }
                                                                              },
                                                                              child: Container(
                                                                                height: 52,
                                                                                decoration: BoxDecoration(
                                                                                  color: AppColors.primaryColor,
                                                                                  borderRadius: BorderRadius.circular(
                                                                                    14,
                                                                                  ),
                                                                                  boxShadow: [
                                                                                    BoxShadow(
                                                                                      color: AppColors.primaryColor.withOpacity(
                                                                                        .18,
                                                                                      ),
                                                                                      blurRadius: 10,
                                                                                      offset: const Offset(
                                                                                        0,
                                                                                        4,
                                                                                      ),
                                                                                    ),
                                                                                  ],
                                                                                ),
                                                                                child: Row(
                                                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                                                  children: [
                                                                                    Icon(
                                                                                      Icons.check_circle_rounded,
                                                                                      color: Colors.white,
                                                                                      size: 20,
                                                                                    ),
                                                                                    SizedBox(
                                                                                      width: 8,
                                                                                    ),
                                                                                    Text(
                                                                                      languagesController.tr(
                                                                                        "CONFIRMATION",
                                                                                      ),
                                                                                      style: TextStyle(
                                                                                        color: Colors.white,
                                                                                        fontWeight: FontWeight.bold,
                                                                                        fontSize: 15,
                                                                                      ),
                                                                                    ),
                                                                                  ],
                                                                                ),
                                                                              ),
                                                                            ),
                                                                          ),
                                                                          SizedBox(
                                                                            width:
                                                                                12,
                                                                          ),
                                                                          Expanded(
                                                                            flex:
                                                                                2,
                                                                            child: GestureDetector(
                                                                              onTap: () {
                                                                                Navigator.pop(
                                                                                  context,
                                                                                );
                                                                              },
                                                                              child: Container(
                                                                                height: 52,
                                                                                decoration: BoxDecoration(
                                                                                  color: Colors.white,
                                                                                  borderRadius: BorderRadius.circular(
                                                                                    14,
                                                                                  ),
                                                                                  border: Border.all(
                                                                                    color: const Color(
                                                                                      0xFFE1DCE4,
                                                                                    ),
                                                                                  ),
                                                                                ),
                                                                                child: Row(
                                                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                                                  children: [
                                                                                    Icon(
                                                                                      Icons.close_rounded,
                                                                                      color: Colors.grey.shade700,
                                                                                      size: 20,
                                                                                    ),
                                                                                    SizedBox(
                                                                                      width: 6,
                                                                                    ),
                                                                                    Text(
                                                                                      languagesController.tr(
                                                                                        "CANCEL",
                                                                                      ),
                                                                                      style: TextStyle(
                                                                                        color: Colors.grey.shade700,
                                                                                        fontWeight: FontWeight.bold,
                                                                                        fontSize: 15,
                                                                                      ),
                                                                                    ),
                                                                                  ],
                                                                                ),
                                                                              ),
                                                                            ),
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    ],
                                                                  )
                                                                : Center(
                                                                    child: Container(
                                                                      height:
                                                                          250,
                                                                      width:
                                                                          250,
                                                                      child: Lottie.asset(
                                                                        'assets/loties/recharge.json',
                                                                      ),
                                                                    ),
                                                                  ),
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                );
                                              },
                                            );
                                          }
                                        }
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 4,
                                        ),
                                        child: Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 11,
                                            vertical: 9,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFEDE8F0),
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withOpacity(
                                                  .015,
                                                ),
                                                blurRadius: 8,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 43,
                                                height: 43,
                                                padding: const EdgeInsets.all(
                                                  4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: const Color(
                                                    0xFFFAF8FC,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(13),
                                                  border: Border.all(
                                                    color: const Color(
                                                      0xFFEDE8F0,
                                                    ),
                                                  ),
                                                ),
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(9),
                                                  child: CachedNetworkImage(
                                                    imageUrl: data
                                                        .service!
                                                        .company!
                                                        .companyLogo
                                                        .toString(),
                                                    fit: BoxFit.contain,
                                                    placeholder: (_, __) =>
                                                        const Center(
                                                          child: SizedBox(
                                                            width: 13,
                                                            height: 13,
                                                            child:
                                                                CircularProgressIndicator(
                                                                  strokeWidth:
                                                                      1.2,
                                                                ),
                                                          ),
                                                        ),
                                                    errorWidget: (_, __, ___) =>
                                                        const Icon(
                                                          Icons
                                                              .business_outlined,
                                                          size: 19,
                                                          color: Color(
                                                            0xFFA39CA8,
                                                          ),
                                                        ),
                                                  ),
                                                ),
                                              ),

                                              const SizedBox(width: 10),

                                              Expanded(
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            data.bundleTitle
                                                                .toString(),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style:
                                                                const TextStyle(
                                                                  fontSize:
                                                                      12.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: Color(
                                                                    0xFF332D38,
                                                                  ),
                                                                ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 6,
                                                        ),
                                                        Obx(() {
                                                          String validityLabel =
                                                              "";

                                                          switch (data
                                                              .validityType
                                                              .toString()) {
                                                            case "unlimited":
                                                              validityLabel =
                                                                  languagesController.tr(
                                                                    "UNLIMITED",
                                                                  );
                                                              break;
                                                            case "monthly":
                                                              validityLabel =
                                                                  languagesController
                                                                      .tr(
                                                                        "MONTHLY",
                                                                      );
                                                              break;
                                                            case "weekly":
                                                              validityLabel =
                                                                  languagesController
                                                                      .tr(
                                                                        "WEEKLY",
                                                                      );
                                                              break;
                                                            case "daily":
                                                              validityLabel =
                                                                  languagesController
                                                                      .tr(
                                                                        "DAILY",
                                                                      );
                                                              break;
                                                            case "hourly":
                                                              validityLabel =
                                                                  languagesController
                                                                      .tr(
                                                                        "HOURLY",
                                                                      );
                                                              break;
                                                            case "nightly":
                                                              validityLabel =
                                                                  languagesController
                                                                      .tr(
                                                                        "NIGHTLY",
                                                                      );
                                                              break;
                                                            case "yearly":
                                                              validityLabel =
                                                                  languagesController
                                                                      .tr(
                                                                        "YEARLY",
                                                                      );
                                                              break;
                                                          }

                                                          return validityLabel
                                                                  .isNotEmpty
                                                              ? Container(
                                                                  padding:
                                                                      const EdgeInsets.symmetric(
                                                                        horizontal:
                                                                            7,
                                                                        vertical:
                                                                            3,
                                                                      ),
                                                                  decoration: BoxDecoration(
                                                                    color: AppColors
                                                                        .primaryColor
                                                                        .withOpacity(
                                                                          .07,
                                                                        ),
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                          9,
                                                                        ),
                                                                  ),
                                                                  child: Text(
                                                                    validityLabel,
                                                                    style: const TextStyle(
                                                                      fontSize:
                                                                          8.5,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w700,
                                                                      color: AppColors
                                                                          .primaryColor,
                                                                    ),
                                                                  ),
                                                                )
                                                              : const SizedBox();
                                                        }),
                                                      ],
                                                    ),

                                                    const SizedBox(height: 7),

                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Container(
                                                            height: 28,
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal: 7,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color:
                                                                  const Color(
                                                                    0xFFFFF4F4,
                                                                  ),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    9,
                                                                  ),
                                                            ),
                                                            child: Row(
                                                              children: [
                                                                const Icon(
                                                                  Icons
                                                                      .south_west_rounded,
                                                                  size: 12,
                                                                  color: Color(
                                                                    0xFFE24B4A,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                  width: 4,
                                                                ),
                                                                Text(
                                                                  languagesController
                                                                      .tr(
                                                                        "BUY",
                                                                      ),
                                                                  style: const TextStyle(
                                                                    fontSize:
                                                                        8.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: Color(
                                                                      0xFFB66B6B,
                                                                    ),
                                                                  ),
                                                                ),
                                                                const Spacer(),
                                                                PriceTextView(
                                                                  price: data
                                                                      .buyingPrice
                                                                      .toString(),
                                                                  textStyle: const TextStyle(
                                                                    fontSize:
                                                                        10.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w800,
                                                                    color: Color(
                                                                      0xFFB94242,
                                                                    ),
                                                                  ),
                                                                ),
                                                                Text(
                                                                  " ${box.read("currency_code")}",
                                                                  style: const TextStyle(
                                                                    fontSize:
                                                                        7.5,
                                                                    color: Color(
                                                                      0xFFB66B6B,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),

                                                        const SizedBox(
                                                          width: 7,
                                                        ),

                                                        Expanded(
                                                          child: Container(
                                                            height: 28,
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal: 7,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color:
                                                                  const Color(
                                                                    0xFFEEF9F4,
                                                                  ),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    9,
                                                                  ),
                                                            ),
                                                            child: Row(
                                                              children: [
                                                                const Icon(
                                                                  Icons
                                                                      .north_east_rounded,
                                                                  size: 12,
                                                                  color: Color(
                                                                    0xFF1D9E75,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                  width: 4,
                                                                ),
                                                                Text(
                                                                  languagesController
                                                                      .tr(
                                                                        "SALE",
                                                                      ),
                                                                  style: const TextStyle(
                                                                    fontSize:
                                                                        8.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: Color(
                                                                      0xFF65A58F,
                                                                    ),
                                                                  ),
                                                                ),
                                                                const Spacer(),
                                                                PriceTextView(
                                                                  price: data
                                                                      .sellingPrice
                                                                      .toString(),
                                                                  textStyle: const TextStyle(
                                                                    fontSize:
                                                                        10.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w800,
                                                                    color: Color(
                                                                      0xFF187D5E,
                                                                    ),
                                                                  ),
                                                                ),
                                                                Text(
                                                                  " ${box.read("currency_code")}",
                                                                  style: const TextStyle(
                                                                    fontSize:
                                                                        7.5,
                                                                    color: Color(
                                                                      0xFF65A58F,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),

                                              const SizedBox(width: 4),

                                              const Icon(
                                                Icons.chevron_right_rounded,
                                                size: 18,
                                                color: Color(0xFFBBB4C0),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              )
                            : (bundleController.isFetching
                                  ? const Center(
                                      child: CircularProgressIndicator(),
                                    )
                                  : RefreshIndicator(
                                      onRefresh: _onPullToRefresh,
                                      child: ListView(
                                        controller: scrollController,
                                        physics:
                                            const AlwaysScrollableScrollPhysics(),
                                        children: [
                                          const SizedBox(height: 80),
                                          Center(
                                            child: Text(
                                              bundleController.hasError.value
                                                  ? ''
                                                  : languagesController.tr(
                                                      "NO_DATA_FOUND",
                                                    ),
                                              style: const TextStyle(
                                                color: Color(0xFF938C9A),
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                          if (emptyInquiryMessages
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 14),
                                            _buildPackageInquiryNoticeCard(
                                              emptyInquiryMessages,
                                            ),
                                            const SizedBox(height: 8),
                                            const Text(
                                              'Please try another number or check again later.',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF938C9A),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ));
                      }),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
