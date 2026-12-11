import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_locales/flutter_locales.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:myBonus/pages/home.dart';
import 'package:myBonus/utils/color.dart';
import 'package:myBonus/utils/constant.dart';
import 'package:myBonus/utils/dimens.dart';
import 'package:myBonus/utils/sharedpref.dart';
import 'package:myBonus/utils/utils.dart';
import 'package:myBonus/webservice/apiservices.dart';
import 'package:myBonus/widget/mytext.dart';

/// Suppression définitive du compte, exigée par Google Play et l'App Store.
///
/// Le serveur demande une preuve d'identité : le mot de passe pour un compte
/// e-mail, sinon le jeton Firebase de la session SMS, Google ou Apple.
class DeleteAccount extends StatefulWidget {
  const DeleteAccount({super.key});

  @override
  State<DeleteAccount> createState() => _DeleteAccountState();
}

class _DeleteAccountState extends State<DeleteAccount> {
  final passwordController = TextEditingController();
  bool needsPassword = false;
  bool showPassword = false;
  bool isDeleting = false;

  @override
  void initState() {
    super.initState();
    _readUserType();
  }

  @override
  void dispose() {
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _readUserType() async {
    final type = await SharedPref().read("usertype");
    if (!mounted) return;
    setState(() => needsPassword = "$type" == Constant.normalLoginType.toString());
  }

  Future<bool> _confirm() async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(Locales.string(context, "deleteaccount")),
        content: Text(Locales.string(context, "deleteaccountconfirm")),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(Locales.string(context, "cancel")),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              Locales.string(context, "deletedefinitively"),
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  Future<void> _delete() async {
    if (isDeleting) return;
    if (needsPassword && passwordController.text.isEmpty) {
      Utils.showSnackbar(context, "pleaseenteryourpassword", true);
      return;
    }
    if (!await _confirm() || !mounted) return;
    setState(() => isDeleting = true);

    String message = "deleteaccountfail";
    try {
      final firebaseUser = FirebaseAuth.instance.currentUser;
      String token = "";
      try {
        token = await firebaseUser?.getIdToken(true) ?? "";
      } catch (e) {
        printLog("getIdToken Exception ===> $e");
      }

      if (!needsPassword && token.isEmpty) {
        message = "deleteaccountrelogin";
      } else {
        final result = await ApiService()
            .deleteAccount(Constant.userID, passwordController.text, token);
        if (result.status == 200) {
          await _clearSession();
          if (!mounted) return;
          Utils.showSnackbar(context, "deleteaccountsuccess", true);
          Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => const Home()),
              (Route route) => false);
          return;
        }
        if (result.status == 401) {
          message =
              needsPassword ? "deleteaccountpassword" : "deleteaccountrelogin";
        }
      }
    } catch (e) {
      printLog("deleteAccount Exception ===> $e");
    }

    if (!mounted) return;
    setState(() => isDeleting = false);
    Utils.showSnackbar(context, message, true);
  }

  // Le compte n'existe plus côté serveur : aucune erreur ici ne doit empêcher
  // d'effacer la session locale.
  Future<void> _clearSession() async {
    try {
      await FirebaseAuth.instance.currentUser?.delete();
    } catch (e) {
      printLog("Firebase delete Exception ===> $e");
    }
    try {
      await FirebaseAuth.instance.signOut();
      await GoogleSignIn().signOut();
    } catch (e) {
      printLog("signOut Exception ===> $e");
    }
    await Utils.saveUserCreds(
        userID: null,
        userName: null,
        userEmail: null,
        userMobile: null,
        usercountryname: null,
        usercountrycode: null,
        userImage: null,
        userPremium: null,
        userType: null);
  }

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).colorScheme.surface;
    return Scaffold(
      backgroundColor: homeAccueilBg(context),
      appBar: AppBar(
        backgroundColor: homeAccueilBg(context),
        foregroundColor: textColor,
        elevation: 0,
        title: MyText(
          color: textColor,
          text: "deleteaccount",
          multilanguage: true,
          fontsize: Dimens.textBig,
          fontwaight: FontWeight.w700,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MyText(
                color: textColor,
                text: "deleteaccountwarning",
                multilanguage: true,
                fontsize: Dimens.textMedium,
                maxline: 12,
                fontwaight: FontWeight.w500,
              ),
              if (needsPassword) ...[
                const SizedBox(height: 25),
                TextField(
                  controller: passwordController,
                  obscureText: !showPassword,
                  style: TextStyle(color: textColor),
                  decoration: InputDecoration(
                    labelText: Locales.string(context, "password"),
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(showPassword
                          ? Icons.visibility_off
                          : Icons.visibility),
                      onPressed: () =>
                          setState(() => showPassword = !showPassword),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 30),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: white,
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: isDeleting ? null : _delete,
                child: isDeleting
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(Locales.string(context, "deletedefinitively")),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
