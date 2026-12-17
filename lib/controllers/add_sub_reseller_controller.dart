import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../global_controller/languages_controller.dart';
import '../utils/api_endpoints.dart';
import 'sub_reseller_controller.dart';

final SubresellerController subresellerController = Get.put(
  SubresellerController(),
);

final LanguagesController languagesController = Get.put(LanguagesController());

class AddSubResellerController extends GetxController {
  // =========================================================
  // IMAGES
  // =========================================================

  var selectedImagePath = ''.obs;
  File? imageFile;

  var selectedIdentityPath = ''.obs;
  var selectedExtraProofPath = ''.obs;

  // =========================================================
  // IDS / DROPDOWNS
  // =========================================================

  var groupId = ''.obs;
  var countryId = ''.obs;
  var provinceId = ''.obs;
  var districtID = ''.obs;
  var currencyID = ''.obs;

  // =========================================================
  // TEXT INPUTS
  // =========================================================

  TextEditingController resellerNameController = TextEditingController();
  TextEditingController contactNameController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController phoneController = TextEditingController();

  // Optional PIN & Password
  TextEditingController pinController = TextEditingController();
  TextEditingController passwordController = TextEditingController();

  final box = GetStorage();

  RxBool isLoading = false.obs;

  // =========================================================
  // IMAGE PICKERS
  // =========================================================

  Future<void> uploadImage() async {
    final pickedImageFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
    );

    if (pickedImageFile != null) {
      selectedImagePath.value = pickedImageFile.path;
      imageFile = File(pickedImageFile.path);

      print("before image tag   $imageFile");
    } else {
      print("No image selected");
    }
  }

  Future<void> uploadIdentityAttachment() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);

    if (picked != null) {
      selectedIdentityPath.value = picked.path;

      print("identity selected: ${selectedIdentityPath.value}");
    } else {
      print("No identity image selected");
    }
  }

  Future<void> uploadExtraOptionalProof() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);

    if (picked != null) {
      selectedExtraProofPath.value = picked.path;

      print("extra proof selected: ${selectedExtraProofPath.value}");
    } else {
      print("No extra proof image selected");
    }
  }

  // =========================================================
  // CREATE WELCOME MESSAGE
  // =========================================================

  String _buildWelcomeMessage({
    required String phone,
    required String pin,
    required String password,
  }) {
    final String displayPin = pin.trim().isNotEmpty
        ? pin.trim()
        : languagesController.tr("NOT_SET");

    final String displayPassword = password.trim().isNotEmpty
        ? password.trim()
        : languagesController.tr("NOT_SET");

    return '''
🎉 ${languagesController.tr("WELCOME_TO_RESELLER_NETWORK")}

${languagesController.tr("SUB_RESELLER_ACCOUNT_CREATED_MESSAGE")}

📱 ${languagesController.tr("PHONE_NUMBER")}: $phone
🔐 ${languagesController.tr("PIN")}: $displayPin
🔑 ${languagesController.tr("PASSWORD")}: $displayPassword

${languagesController.tr("KEEP_LOGIN_CREDENTIALS_SECURE")}

${languagesController.tr("THANK_YOU_FOR_CHOOSING_US")} 🌟
'''
        .trim();
  }

  // =========================================================
  // SUCCESS DIALOG
  // =========================================================

  void showCreatedSuccessDialog({
    required String phone,
    required String pin,
    required String password,
  }) {
    final String message = _buildWelcomeMessage(
      phone: phone,
      pin: pin,
      password: password,
    );

    Get.dialog(
      Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 500),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.12),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // =====================================================
              // SUCCESS ICON
              // =====================================================
              Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(.10),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  size: 50,
                  color: Colors.green,
                ),
              ),

              const SizedBox(height: 14),

              // =====================================================
              // TITLE
              // =====================================================
              Text(
                languagesController.tr("ACCOUNT_CREATED_SUCCESSFULLY"),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2E2833),
                ),
              ),

              const SizedBox(height: 16),

              // =====================================================
              // MESSAGE BODY
              // =====================================================
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 360),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F7F9),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFEDE8F0)),
                ),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: SelectableText(
                    message,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.65,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF4A444F),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // =====================================================
              // COPY + SHARE
              // =====================================================
              Row(
                children: [
                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          await Clipboard.setData(ClipboardData(text: message));

                          Fluttertoast.showToast(
                            msg: languagesController.tr(
                              "FULL_ACCOUNT_MESSAGE_COPIED",
                            ),
                            toastLength: Toast.LENGTH_SHORT,
                            gravity: ToastGravity.BOTTOM,
                            backgroundColor: Colors.black87,
                            textColor: Colors.white,
                            fontSize: 14,
                          );
                        },
                        child: Container(
                          height: 50,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF5F2F7),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE9E3EC)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.copy_all_rounded,
                                size: 19,
                                color: Color(0xFF625A68),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                languagesController.tr("COPY_ALL"),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF625A68),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          await Share.share(
                            message,
                            subject: languagesController.tr(
                              "SUB_RESELLER_ACCOUNT",
                            ),
                          );
                        },
                        child: Container(
                          height: 50,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2E2833),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.share_rounded,
                                size: 19,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                languagesController.tr("SHARE"),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // =====================================================
              // CLOSE
              // =====================================================
              SizedBox(
                width: double.infinity,
                height: 46,
                child: TextButton(
                  onPressed: () {
                    Get.back();
                  },
                  style: TextButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    languagesController.tr("CLOSE"),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF8F8895),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      barrierDismissible: false,
    );
  }

  // =========================================================
  // SUBMIT
  // =========================================================

  Future<void> addNow() async {
    try {
      isLoading.value = true;

      final headers = {'Authorization': 'Bearer ${box.read("userToken")}'};

      // Keep values before clearing.
      final String createdPhone = phoneController.text.trim();
      final String createdPin = pinController.text.trim();
      final String createdPassword = passwordController.text.trim();

      final Map<String, String> fields = {
        'reseller_name': resellerNameController.text.trim(),

        'contact_name': contactNameController.text.trim(),

        'email': emailController.text.trim().isNotEmpty
            ? emailController.text.trim()
            : '${phoneController.text.trim()}@gmail.com',

        'phone': phoneController.text.trim(),

        'sub_reseller_comission_group_id': groupId.value,

        'country_id': countryId.value,

        'province_id': provinceId.value,

        'districts_id': districtID.value,

        'currency_preference_id': box.read("currencypreferenceID").toString(),
      };

      // =====================================================
      // PIN OPTIONAL
      // =====================================================

      if (createdPin.isNotEmpty) {
        fields['pin'] = createdPin;
      }

      // =====================================================
      // PASSWORD OPTIONAL
      // =====================================================

      if (createdPassword.isNotEmpty) {
        fields['password'] = createdPassword;
      }

      final url = Uri.parse("${ApiEndPoints.baseUrl}sub-resellers");

      final request = http.MultipartRequest('POST', url);

      request.headers.addAll(headers);

      request.fields.addAll(fields);

      // =====================================================
      // PROFILE IMAGE
      // =====================================================

      if (selectedImagePath.value.isNotEmpty) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'profile_image_url',
            selectedImagePath.value,
            filename: "profile.jpg",
          ),
        );
      }

      // =====================================================
      // IDENTITY IMAGE
      // =====================================================

      if (selectedIdentityPath.value.isNotEmpty) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'reseller_identity_attachment',
            selectedIdentityPath.value,
            filename: "identity.jpg",
          ),
        );
      }

      // =====================================================
      // EXTRA PROOF
      // =====================================================

      if (selectedExtraProofPath.value.isNotEmpty) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'extra_optional_proof',
            selectedExtraProofPath.value,
            filename: "extra_proof.jpg",
          ),
        );
      }

      // =====================================================
      // SEND
      // =====================================================

      final streamed = await request.send();

      final httpResponse = await http.Response.fromStream(streamed);

      print("STATUS CODE: ${streamed.statusCode}");
      print("RESPONSE BODY: ${httpResponse.body}");

      dynamic res;

      try {
        res = jsonDecode(httpResponse.body);
      } catch (_) {
        res = null;
      }

      // =====================================================
      // SUCCESS
      // =====================================================

      if (streamed.statusCode == 201) {
        // Refresh reseller list
        subresellerController.fetchSubReseller();

        // ===================================================
        // CLEAR TEXT INPUTS
        // ===================================================

        resellerNameController.clear();
        contactNameController.clear();
        emailController.clear();
        phoneController.clear();
        pinController.clear();
        passwordController.clear();

        // ===================================================
        // CLEAR DROPDOWNS
        // ===================================================

        currencyID.value = '';
        countryId.value = '';
        provinceId.value = '';
        districtID.value = '';
        groupId.value = '';

        // ===================================================
        // CLEAR IMAGES
        // ===================================================

        selectedImagePath.value = '';
        selectedIdentityPath.value = '';
        selectedExtraProofPath.value = '';

        imageFile = null;

        // ===================================================
        // SHOW FULL WELCOME MESSAGE DIALOG
        // ===================================================

        showCreatedSuccessDialog(
          phone: createdPhone,
          pin: createdPin,
          password: createdPassword,
        );
      }
      // =====================================================
      // ERROR
      // =====================================================
      else {
        final msg = (res is Map && res['message'] != null)
            ? res['message'].toString()
            : languagesController.tr("SOMETHING_WENT_WRONG");

        Get.snackbar(
          languagesController.tr("WRONG"),
          msg,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      print("ADD SUB RESELLER ERROR: $e");

      Get.snackbar(
        languagesController.tr("ERROR"),
        e.toString(),
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  // =========================================================
  // CLOSE
  // =========================================================

  @override
  void onClose() {
    resellerNameController.dispose();
    contactNameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    pinController.dispose();
    passwordController.dispose();

    super.onClose();
  }
}
