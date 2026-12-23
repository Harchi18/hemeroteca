const _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', //
  'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

DateTime soloDia(DateTime f) => DateTime(f.year, f.month, f.day);

String fechaIso(DateTime f) =>
    '${f.year.toString().padLeft(4, '0')}-'
    '${f.month.toString().padLeft(2, '0')}-'
    '${f.day.toString().padLeft(2, '0')}';

String diaYMes(DateTime f) => '${f.day} de ${_meses[f.month - 1]}';

/// «8 ene», para donde no cabe más.
String diaCorto(DateTime f) =>
    '${f.day} ${_meses[f.month - 1].substring(0, 3)}';

String mesYAnio(DateTime f) {
  final mes = _meses[f.month - 1];
  return '${mes[0].toUpperCase()}${mes.substring(1)} ${f.year}';
}

/// En UTC para que el cambio de hora no se coma un día.
int diasHasta(DateTime fecha, DateTime hoy) => DateTime.utc(
  fecha.year,
  fecha.month,
  fecha.day,
).difference(DateTime.utc(hoy.year, hoy.month, hoy.day)).inDays;

String cuentaAtras(DateTime fecha, DateTime hoy) {
  final dias = diasHasta(fecha, hoy);
  if (dias == 0) return 'Hoy';
  if (dias == 1) return 'Mañana';
  if (dias < 0) return 'Ya a la venta';
  return 'En $dias días';
}
