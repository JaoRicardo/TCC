import 'package:flutter/material.dart';

/// Cores da identidade visual do site (front-acamp/src/lib/styles/acesso.css).
class Cores {
  static const azul = Color(0xFF1B2F5E); // azul vitral
  static const azulClaro = Color(0xFF25407F);
  static const azulNoite = Color(0xFF0F1D3D);
  static const ouro = Color(0xFFB69E55);
  static const ouroClaro = Color(0xFFD6BE72);
  static const ouroTexto = Color(0xFF7A6528);
  static const ouroBorda = Color(0xFF9C8642);
  static const vermelho = Color(0xFF9B2C2C);
  static const marfim = Color(0xFFF7F2E7); // fundo das telas
  static const pergaminho = Color(0xFFFFFDF8); // fundo dos cartões
  static const borda = Color(0xFFD9CCA6);
  static const bordaSuave = Color(0xFFE3D8BC);
  static const tinta = Color(0xFF1E2233); // texto
  static const tinta3 = Color(0xFF4F5468); // texto secundário
  static const campoBorda = Color(0xFFA39363);
  static const dica = Color(0xFF6B6E7D);
  static const erroFundo = Color(0xFFF6E2DF);
  static const erroBorda = Color(0xFFE6BDB6);
  static const erroTexto = Color(0xFF842424);
  static const douradoSuave = Color(0xFFFBF6E6);
  static const botaoMostrar = Color(0xFFF4EEDD);
  static const verde = Color(0xFF2F6B3F);
}

/// Fontes do site, empacotadas no app (assets/fontes) para não depender de internet.
class Fontes {
  static const titulo = 'Cormorant'; // Cormorant Garamond
  static const texto = 'SourceSans'; // Source Sans 3
}

/// Estilo dos títulos grandes (Cormorant), como os h1/h2 do site.
TextStyle estiloTitulo(double tamanho, {Color cor = Cores.azul}) => TextStyle(
  fontFamily: Fontes.titulo,
  fontSize: tamanho,
  fontWeight: FontWeight.w700,
  color: cor,
  height: 1.15,
);

ThemeData criarTema() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: Fontes.texto,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Cores.azul,
      primary: Cores.azul,
      secondary: Cores.ouro,
      error: Cores.vermelho,
      surface: Cores.pergaminho,
      onSurface: Cores.tinta,
    ),
    scaffoldBackgroundColor: Cores.marfim,
  );

  final bordaCampo = OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: Cores.campoBorda),
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: Cores.tinta,
      displayColor: Cores.tinta,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Cores.pergaminho,
      foregroundColor: Cores.azul,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: Fontes.titulo,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: Cores.azul,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: const TextStyle(color: Color(0xFF8A8C99)),
      border: bordaCampo,
      enabledBorder: bordaCampo,
      focusedBorder: bordaCampo.copyWith(
        borderSide: const BorderSide(color: Cores.azul, width: 2),
      ),
      errorBorder: bordaCampo.copyWith(
        borderSide: const BorderSide(color: Cores.vermelho, width: 1.5),
      ),
      focusedErrorBorder: bordaCampo.copyWith(
        borderSide: const BorderSide(color: Cores.vermelho, width: 2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Cores.pergaminho,
      indicatorColor: Cores.douradoSuave,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (estados) => TextStyle(
          fontFamily: Fontes.texto,
          fontSize: 13,
          fontWeight: estados.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: estados.contains(WidgetState.selected)
              ? Cores.azul
              : Cores.tinta3,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (estados) => IconThemeData(
          color: estados.contains(WidgetState.selected)
              ? Cores.azul
              : Cores.tinta3,
        ),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Cores.azul,
      behavior: SnackBarBehavior.floating,
    ),
  );
}
