import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsProvider extends ChangeNotifier {
  static const _localeKey = 'app_locale';
  static const _voiceKey = 'voice_enabled';
  static const _textScaleKey = 'text_scale';
  static const _languageChosenKey = 'language_chosen';

  Locale _locale = const Locale('en');
  bool _voiceEnabled = true;
  double _textScale = 1.0;
  bool _languageChosen = false;

  Locale get locale => _locale;
  bool get voiceEnabled => _voiceEnabled;
  double get textScale => _textScale;
  bool get languageChosen => _languageChosen;

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final lang = prefs.getString(_localeKey) ?? 'en';
    _locale = Locale(lang);
    _voiceEnabled = prefs.getBool(_voiceKey) ?? true;
    _textScale = prefs.getDouble(_textScaleKey) ?? 1.0;
    _languageChosen = prefs.getBool(_languageChosenKey) ?? false;
    notifyListeners();
  }

  Future<void> setLocale(String languageCode) async {
    _locale = Locale(languageCode);
    _languageChosen = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localeKey, languageCode);
    await prefs.setBool(_languageChosenKey, true);
    notifyListeners();
  }

  Future<void> setVoiceEnabled(bool enabled) async {
    _voiceEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_voiceKey, enabled);
    notifyListeners();
  }

  Future<void> setTextScale(double scale) async {
    _textScale = scale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_textScaleKey, scale);
    notifyListeners();
  }
}
