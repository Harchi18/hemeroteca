# Hemeroteca

App de Android para llevar tu colección de manga y los animes que has visto. Nació de un problema concreto: estar delante de la estantería de la tienda y no saber **qué tomo te toca comprar**.

| Qué comprar | Mi manga | Una serie | Un tomo |
|---|---|---|---|
| ![Lista de lo que toca comprar](docs/capturas/comprar_light.png) | ![Estantería con las portadas](docs/capturas/manga_light.png) | ![Los tomos de una serie, a color los que tienes](docs/capturas/serie_light.png) | ![Ficha de un tomo](docs/capturas/tomo_light.png) |

| Por leer | Estadísticas | Novedades | Un anime |
|---|---|---|---|
| ![Pila de lectura](docs/capturas/leer_light.png) | ![Gasto y ritmo de lectura](docs/capturas/estadisticas_light.png) | ![Lo que sale cada semana](docs/capturas/novedades_light.png) | ![Las temporadas de un anime](docs/capturas/temporadas_light.png) |

Los títulos y las portadas de las capturas son inventados. También hay [tema oscuro](docs/capturas/manga_dark.png).

## Qué hace

- **Buscar y listo:** escribes el título, en español si quieres, sale la portada y tocas el último tomo que tienes.
- **Comprar:** el siguiente tomo de cada serie con su portada, los huecos que te faltan, lo que buscas y lo que aún no ha salido.
- **Manga:** tu estantería con las portadas españolas. Cada tomo tiene su ficha: precio, nota, fechas, dónde está y tu foto si no hay portada. También puedes hacer tus listas.
- **Leer:** el siguiente tomo que te toca de cada serie, y cuánto llevas leído y gastado.
- **Novedades:** lo que sale cada semana en España, por editoriales, y un aviso el día que salga lo que sigues.
- **Anime:** cada uno sale una vez, con sus temporadas dentro. Se marca como visto con un toque, o episodio a episodio.
- **Escáner:** lee el código de barras y te dice si ya tienes el tomo. Si la serie es nueva, la añade.
- **Sin cuenta:** todo se guarda en el móvil y funciona sin conexión.
- **Copia en la nube, si quieres:** entras con un enlace al correo y tu colección se mantiene igual en todos tus móviles.

## Instalarla

Descarga `hemeroteca-apk` de la última ejecución correcta en **Actions** e instala `app-arm64-v8a-release.apk`, el que sirve para casi cualquier móvil actual. Las versiones nuevas se instalan encima sin perder nada; aun así, haz una copia en Ajustes de vez en cuando.

## De dónde salen los datos

**Tomos españoles:** de [`catalogo/catalogo.json`](catalogo/catalogo.json), que se mantiene a mano: qué ha salido, qué va a salir y el código de barras de cada tomo. Las fechas vienen de los anuncios de las editoriales y llevan su fuente. La app se queda siempre con la versión más nueva que haya visto, así que sin cobertura no da datos viejos. Una fecha apuntada por ti manda sobre la del catálogo.

```json
{
  "titulo": "Título de la serie",
  "editorial": "Editorial",
  "publicados": 4,
  "total": null,
  "lanzamientos": [
    { "tomo": 5, "fecha": "2027-01-15", "precio": 9.95, "fuente": "https://..." }
  ],
  "isbns": { "1": ["978..."] }
}
```

**Lo que no está en el catálogo:**

- Los códigos de barras, de la [Biblioteca Nacional de España](https://www.bne.es), que deja consultar sus fichas desde programas (protocolo SRU).
- Las series, de [MangaUpdates](https://www.mangaupdates.com). La app se identifica y nunca pregunta más de dos veces por segundo, como piden sus normas.
- El anime, de [Kitsu](https://kitsu.app). Quien prefiera [TMDB](https://www.themoviedb.org/settings/api) puede pegar su clave gratuita en Ajustes. This product uses the TMDB API but is not endorsed or certified by TMDB.
- Los títulos en español, de [Wikidata](https://www.wikidata.org): así «El viaje de Chihiro» encuentra «Spirited Away».

**Portadas:** con el código de barras se sabe cuál es la de la edición española, que se descarga de [Casa del Libro](https://www.casadellibro.com). Se guardan en el móvil para verlas sin cobertura y son de sus autores y editoriales; en el repositorio no hay ninguna.

## La copia en la nube

Usa [Supabase](https://supabase.com) y es opcional. Solo guarda tu correo y tu colección, en la Unión Europea, y se borra todo desde Ajustes.

- **Dos móviles a la vez no se pisan.** Cada uno recuerda lo último que tenían igual y mezcla los cambios de ambos tomo a tomo ([`fusion.dart`](lib/modelo/fusion.dart)). Si alguien guarda entre medias, el número de revisión no coincide y se vuelve a mezclar.
- **Cada uno ve solo lo suyo.** Lo garantiza la base de datos con seguridad por filas ([migración](supabase/migrations/0001_copias.sql) y [prueba](supabase/tests/permisos.sql)), no la app. Por eso la clave que lleva el código puede ser pública.

Para usar tu propio proyecto: ejecuta la migración, pon `io.github.harchi18.hemeroteca://entrar` en *Authentication > URL Configuration* y cambia la dirección y la clave en [`nube.dart`](lib/datos/nube.dart).

## Cómo está hecha

Flutter y Material 3, sin gestor de estado externo: con `ChangeNotifier` basta para una app de este tamaño.

- `lib/modelo`: las reglas (qué comprar, huecos, episodios, fechas), sin nada de interfaz.
- `lib/datos`: guardar la colección, el catálogo, las búsquedas, las fotos y los avisos.
- `lib/pantallas`: la interfaz. Las animaciones están en [`efectos.dart`](lib/pantallas/efectos.dart) y todas se apagan con «Quitar animaciones» de Android.
- `test`: pruebas de las reglas, los datos, las pantallas (también con la letra al doble) y el catálogo.

```sh
flutter pub get
flutter test --exclude-tags capturas
flutter run
```

Por qué está hecha así: [decisiones](docs/decisiones.md).

Los títulos usan [Dela Gothic One](https://github.com/syakuzen/DelaGothic), con [licencia OFL](recursos/DelaGothicOne-OFL.txt).

Cada cambio en `main` pasa las pruebas y genera el APK en GitHub Actions.
