# Guía de uso de Stackvane

*[All languages · 所有語言](README.md)*

## Instalación

1. Descarga `Stackvane.dmg` desde [Releases](https://github.com/jackie30O7/Stackvane/releases/latest), ábrelo y arrastra **Stackvane** al acceso directo de Aplicaciones.
2. Stackvane no está notarizado por Apple (usa un certificado autofirmado), así que macOS lo bloquea la primera vez. Ábrelo una vez y luego, en **Ajustes del Sistema → Privacidad y seguridad**, haz clic en **Abrir igualmente**.
3. El asistente de permisos se abre en el centro de la pantalla. Complétalo de arriba abajo.

Stackvane vive en la barra de menús. Muestra todas las apps y paquetes de tu Mac con su origen, versión y proveedor, busca actualizaciones y las instala por ti.

## La luz de la barra de menús
- **Verde**: todo está al día. **Rojo**: hay actualizaciones. **Cian**: actualizando. **Hueca**: comprobando o aún sin comprobar.
- Haz clic en la luz para abrir el panel.

## El panel de la barra de menús
- Muestra todo lo que tiene actualización. Escribe para buscar.
- **↑ ↓** seleccionan un elemento, **Retorno** o **doble clic** lo actualizan, el **clic derecho** muestra más acciones y **⌘F** va al campo de búsqueda.
- **Esc** quita la selección; púlsalo otra vez para cerrar el panel.
- Las actualizaciones iniciadas aquí muestran su progreso en el panel, sin abrir la ventana principal.

## La ventana principal
- La barra lateral filtra por grupo u origen. Las tarjetas de arriba (actualizaciones, actualizaciones importantes, etc.) se pueden pulsar para ver sus elementos.
- **⌘F**, **↑ ↓**, **Retorno**, **doble clic** y **clic derecho** funcionan igual que en el panel. **Esc** quita la selección y después la búsqueda.
- **⌘-clic** o **⇧-clic** selecciona varios elementos; **Retorno** o el botón de arriba a la derecha actualiza solo esos.
- **No se puede actualizar** muestra los elementos que Stackvane no puede actualizar, con el motivo en la columna **Estado**.
- Haz clic en el título de una columna (**Nombre**, **Origen**, **Versión** o **Estado**) para ordenar por ella. Vuelve a hacer clic para invertir el orden.
- **Exportar lista…**, en el menú **Ordenar y filtrar**, guarda la lista que estás viendo como archivo CSV para Numbers o Excel.

## Actualizar
- Las actualizaciones se ejecutan dentro de Stackvane con una barra de progreso.
- Si una actualización necesita tu contraseña, Stackvane la pide en su propia ventana. Solo se guarda si eliges **Guardar en el llavero**.
- Algunas apps deben cerrarse antes de actualizarse. Stackvane te lo pregunta primero.
- Haz clic derecho en un elemento y elige **Omitir versión …** para que no te avise más de esa versión.
- Elige **No mostrar nunca actualizaciones** para ocultar todas las actualizaciones de un elemento. Puedes deshacerlo en Ajustes › **Versiones omitidas**.
- Haz clic derecho en una actualización y elige **Novedades** para ver los cambios antes de actualizar. Solo aparece si Stackvane conoce la página.

## Instalar y eliminar
- Haz clic en **+** en la parte superior de la ventana principal (o pulsa **⌘N**) para abrir **Instalar software** y escribe un nombre o pega una dirección de GitHub para instalar con Homebrew.
- Si Homebrew no lo tiene, usa **Buscar el tap del autor**. Antes de instalar se muestra la procedencia y solo se confía en ese elemento.
- Activa **Buscar también en el App Store** para incluir resultados del App Store. El texto de búsqueda se envía entonces a Apple. Las apps gratuitas se instalan aquí; las de pago se abren en el App Store. Se necesita la herramienta gratuita mas.
- **Más del autor de Stackvane**, en la barra lateral, muestra otras apps del autor. Si tu Mac no tiene Homebrew, Stackvane ofrece descargar su instalador oficial.
- Para usar Terminal, activa **Usar el comando “stackvane” en Terminal** en Ajustes › General y escribe `stackvane help`.
- Haz clic en el icono de papelera al final de la fila (o clic derecho y **Desinstalar…**) para desinstalar. La app se muestra junto con los archivos que deja; los seleccionados van a la papelera. Lo que otras apps podrían usar no aparece preseleccionado. Los datos de iCloud y tus documentos no se tocan. Los elementos de Homebrew que otros paquetes siguen usando no se pueden eliminar.
- Cada archivo indica por qué se ha asociado a la app. Los datos que quizá solo existan en este Mac, como mensajes, marcadores o máquinas virtuales, aparecen en la lista pero no se seleccionan. Tras desinstalar, haz clic en **Devolver a su sitio** en la misma ventana o en **Historial de actualizaciones** para restaurar los archivos hasta que vacíes la papelera. Una app eliminada por Homebrew hay que volver a instalarla.

## De dónde vienen las actualizaciones
- **Gestores de paquetes**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts y extensiones de VS Code. Las apps de Setapp, pip, Nix y conda solo se muestran y se dejan a sus propias herramientas.
- **Apps descargadas de la web**: el canal de actualización de la propia app (Sparkle o Electron), el servidor del fabricante, las recetas de la comunidad de OpenUpdater (sincronizadas una vez al día), las reglas de Installomator y los datos de Homebrew Cask.
- **Apps propias** en la carpeta que eliges en Ajustes › Orígenes › Carpeta de apps propias: se comparan con su carpeta de código y con sus versiones publicadas en GitHub, Gitee, Codeberg, GitLab y sitios similares, y se compilan de nuevo desde el código.
- Un origen sin nada instalado queda desactivado y se activa solo cuando aparece algo.

## Ajustes
- **Estilo**: nueve aspectos para las ventanas de Stackvane. **Nativo** (el predeterminado) sigue el modo claro u oscuro y el color de realce del Mac, como el Finder.
- **General**: idioma, abrir al iniciar sesión y asistente de permisos.
- **Búsqueda de actualizaciones**: frecuencia, comprobar al abrir, notificaciones, instalación automática de actualizaciones menores de herramientas de desarrollo (desactivada por omisión), dependencias de Homebrew y sincronización de recetas de la comunidad.
- **Orígenes**: desactiva un origen para quitarlo de la lista, del número de actualizaciones y de la luz.
- **Historial de actualizaciones**: qué se actualizó y cuándo.

## Permisos
- El asistente de permisos se abre la primera vez que inicias Stackvane. Después, ábrelo desde **Ajustes › General › Permisos…**.
- **Gestión de apps** permite a Stackvane reemplazar apps al actualizar. **Automatización** le permite cerrar apps antes de actualizarlas. Las **Notificaciones** te avisan de nuevas actualizaciones.
- **Acceso total al disco**: Necesario para eliminar todo lo que deja una app. Sin él, macOS no permite tocar los datos de otras apps.
- Cada botón abre la página correcta de Ajustes del Sistema. Cuando un permiso está activo, aparece un **Activado** verde.

## Consejos
- Si iniciaste sesión en la CLI de GitHub (`gh`), Stackvane usa esa sesión para comprobar GitHub, lo que permite muchas más comprobaciones por hora.
- ¿Algún problema? Usa **Ajustes › Ayuda y soporte › Informar de un problema…**.
