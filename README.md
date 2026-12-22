# Hemeroteca

App de Android para llevar tu colección de manga y saber, delante de la estantería, **qué tomo te toca comprar**.

| Qué comprar | Una serie | Próximos |
|---|---|---|
| ![Lista de lo que toca comprar](docs/capturas/comprar_light.png) | ![Tomos de una serie](docs/capturas/serie_light.png) | ![Próximas salidas](docs/capturas/proximos_light.png) |

Las series de las capturas son inventadas.

## Qué hace

- **Qué comprar:** el siguiente tomo de cada serie y los huecos que te faltan.
- **Colección:** marca los tomos que tienes y los leídos. Añade muchos de golpe con «1-14, 16».
- **Próximos:** las fechas de salida de tus series.
- **Escáner:** lee el código de barras y te dice si ya tienes el tomo. La primera vez le dices cuál es y lo recuerda.
- **Sin cuenta:** todo se guarda en el móvil, funciona sin conexión y puedes hacer copia de seguridad.

## De dónde salen las fechas

De [`catalogo/catalogo.json`](catalogo/catalogo.json), que se mantiene a mano a partir de los anuncios de las editoriales. La app lo descarga al abrirse y, sin conexión, usa la copia que lleva dentro. Una fecha apuntada por ti manda sobre la del catálogo.

```json
{
  "titulo": "Título de la serie",
  "editorial": "Editorial",
  "publicados": 4,
  "total": null,
  "lanzamientos": [{ "tomo": 5, "fecha": "2027-01-15", "isbn": "978..." }]
}
```

## Cómo está hecha

Flutter, con pocas dependencias:

- `lib/modelo`: las reglas (qué comprar, huecos, fechas), sin nada de interfaz.
- `lib/datos`: guardar la colección y leer el catálogo.
- `lib/pantallas`: la interfaz.
- `test`: pruebas de las reglas, de las pantallas y del catálogo.

```sh
flutter pub get
flutter test --exclude-tags capturas
flutter run
```

Cada cambio en `main` pasa las pruebas y genera el APK en GitHub Actions.

## Lo siguiente

- Sección de anime: pelis y series, vistas y pendientes.
- Aviso en el móvil el día que sale un tomo.
