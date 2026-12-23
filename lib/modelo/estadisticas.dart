import 'anime.dart';
import 'serie.dart';

/// Cuántos hubo en un mes.
typedef Mes = ({DateTime mes, int comprados, int leidos});

/// Los números de la colección. Se calculan al abrir la pantalla.
class Estadisticas {
  Estadisticas(List<Serie> series, List<Anime> animes, DateTime hoy) {
    final porMes = <DateTime, (int, int)>{
      for (var i = 11; i >= 0; i--)
        DateTime(hoy.year, hoy.month - i): (0, 0),
    };
    void sumar(DateTime? dia, {required bool compra}) {
      if (dia == null) return;
      final mes = DateTime(dia.year, dia.month);
      final (c, l) = porMes[mes] ?? (-1, -1);
      if (c < 0) return; // Más viejo que un año.
      porMes[mes] = compra ? (c + 1, l) : (c, l + 1);
    }

    for (final s in series) {
      if (s.tengo.isEmpty) continue;
      this.series++;
      if (s.completa) completas++;
      tomos += s.tengo.length;
      leidos += s.tengo.where(s.leidos.contains).length;
      final editorial = s.editorial.isEmpty ? 'Sin editorial' : s.editorial;
      porEditorial[editorial] =
          (porEditorial[editorial] ?? 0) + s.tengo.length;
      for (final n in s.tengo) {
        final precio = s.precioDe(n);
        if (precio == null) {
          sinPrecio++;
        } else {
          gastado += precio;
        }
        sumar(s.fichas[n]?.comprado, compra: true);
      }
      for (final n in s.leidos) {
        sumar(s.fichas[n]?.leido, compra: false);
      }
    }
    meses = [
      for (final MapEntry(key: mes, value: (c, l)) in porMes.entries)
        (mes: mes, comprados: c, leidos: l),
    ];
    for (final a in animes) {
      if (a.tipo == TipoAnime.peli) {
        if (a.estado == EstadoAnime.vista) pelis++;
      } else {
        episodios += a.vistos;
        if (a.estado == EstadoAnime.vista) seriesVistas++;
      }
    }
  }

  int series = 0;
  int completas = 0;
  int tomos = 0;
  int leidos = 0;
  double gastado = 0;

  /// Tomos de los que no se sabe el precio: el gasto se queda corto.
  int sinPrecio = 0;
  final porEditorial = <String, int>{};
  late final List<Mes> meses;

  int episodios = 0;
  int seriesVistas = 0;
  int pelis = 0;

  int get porLeer => tomos - leidos;

  /// De más a menos tomos.
  List<MapEntry<String, int>> get editoriales =>
      porEditorial.entries.toList()
        ..sort((a, b) => b.value != a.value
            ? b.value - a.value
            : a.key.compareTo(b.key));

  bool get hayMeses => meses.any((m) => m.comprados > 0 || m.leidos > 0);
}
