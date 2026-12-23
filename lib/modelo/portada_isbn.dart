/// La portada de una edición española a partir de su código: la de la ficha de
/// Casa del Libro, que las tiene casi todas y las sirve abiertas.
String? portadaIsbn(String? isbn) => isbn == null || isbn.length != 13
    ? null
    : 'https://imagessl${isbn[12]}.casadellibro.com/a/l/s7/'
          '${isbn.substring(11)}/$isbn.webp';

/// La misma en pequeño, para las cuadrículas. Null si no tiene.
String? miniaturaDe(String? portada) =>
    portada != null && portada.contains('.casadellibro.com/a/l/s7/')
    ? portada.replaceFirst('/s7/', '/s5/')
    : null;
