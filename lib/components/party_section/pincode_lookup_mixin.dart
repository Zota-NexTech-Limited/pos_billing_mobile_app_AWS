import 'package:flutter/material.dart';
import 'package:pos_billing/repository/party_section_repository.dart';

/// Pincode → City / District / State / Country (locked fields), same as the web.
/// A lookup superseded by newer typing is dropped.
mixin PincodeLookupMixin<T extends StatefulWidget> on State<T> {
  bool pinLoading = false;
  bool pinVerified = false;
  String? pinError;
  String _latestPin = '';

  /// [fill] gets the looked-up place, or null to clear the locked fields.
  void onPincodeChanged(String value, void Function(PincodeInfo? info) fill) {
    final pin = value.trim();
    _latestPin = pin;
    setState(() {
      pinVerified = false;
      pinError = null;
    });
    if (pin.length < 6) {
      fill(null);
      setState(() {});
      return;
    }
    setState(() => pinLoading = true);
    PartySectionRepository.instance.lookupPincode(pin).then((info) {
      if (!mounted || pin != _latestPin) return;
      setState(() {
        pinLoading = false;
        pinVerified = info != null;
        pinError = info == null ? 'Invalid pincode' : null;
        fill(info);
      });
    });
  }
}
