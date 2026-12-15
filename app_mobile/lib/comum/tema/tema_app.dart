import 'package:flutter/material.dart';

import 'package:app_mobile/comum/tema/cores_app.dart';

// Tema da app (usado no MaterialApp, em app.dart): botões, campos e barras.
class TemaApp {
  static final claro = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: CoresApp.fundo,
    colorScheme: ColorScheme.fromSeed(
      seedColor: CoresApp.dourado,
      primary: CoresApp.dourado,
      onPrimary: CoresApp.textoForte,
      surface: CoresApp.superficie,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: CoresApp.superficie,
      surfaceTintColor: CoresApp.superficie,
      foregroundColor: CoresApp.textoForte,
    ),
    // Janelas que abrem de baixo (showModalBottomSheet): brancas, como os
    // cartões. Sem isto, o Material 3 pinta-as com um tom tirado do dourado,
    // que não é nenhuma das cores da app.
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: CoresApp.superficie,
      modalBackgroundColor: CoresApp.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: CoresApp.superficie,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: const TextStyle(color: CoresApp.textoSuave),
      helperStyle: const TextStyle(fontSize: 12, color: CoresApp.textoSuave),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      // Todos os campos (texto, listas e datas) com o mesmo contorno claro,
      // dourado ao escrever, como o CampoTexto e o site
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CoresApp.linha),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CoresApp.dourado),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: CoresApp.dourado,
        foregroundColor: CoresApp.textoForte,
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        foregroundColor: CoresApp.textoForte,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
    ),
  );
}
