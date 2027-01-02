// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get languageName => 'Español';

  @override
  String get language => 'Idioma';

  @override
  String get languageDescription => 'Elige el idioma de la app';

  @override
  String get uploadSessionFailed => 'No se pudo crear la sesión de subida';

  @override
  String get requestFailed => 'La solicitud falló';

  @override
  String get used => 'Usado';

  @override
  String get storageSpace => 'Almacenamiento';

  @override
  String get usedSpace => 'Espacio usado';

  @override
  String get totalCapacity => 'Capacidad total';

  @override
  String get freeSpace => 'Espacio libre';

  @override
  String updatedAt(Object time) {
    return 'Actualizado: $time';
  }

  @override
  String get cancel => 'Cancelar';

  @override
  String get ok => 'Aceptar';

  @override
  String get sortBy => 'Ordenar por';

  @override
  String get switchToAscending => 'Cambiar a orden ascendente';

  @override
  String get switchToDescending => 'Cambiar a orden descendente';

  @override
  String get loadDetailsFailed => 'No se pudieron obtener los detalles';

  @override
  String get type => 'Tipo';

  @override
  String get folder => 'Carpeta';

  @override
  String fileOfType(Object ext) {
    return 'Archivo $ext';
  }

  @override
  String get file => 'Archivo';

  @override
  String get size => 'Tamaño';

  @override
  String get createdTime => 'Creado';

  @override
  String get modifiedTime => 'Modificado';

  @override
  String get path => 'Ruta';

  @override
  String get shareStatus => 'Uso compartido';

  @override
  String get shared => 'Compartido';

  @override
  String get notShared => 'No compartido';

  @override
  String get uploadedBy => 'Subido por';

  @override
  String get storagePolicy => 'Política de almacenamiento';

  @override
  String get versionHistory => 'Historial de versiones';

  @override
  String get versionCurrent => 'Versión actual';

  @override
  String get versionActions => 'Acciones de la versión';

  @override
  String get restoreVersion => 'Restaurar como actual';

  @override
  String restoreVersionConfirm(Object time) {
    return 'La versión del $time pasará a ser el contenido actual de este archivo.';
  }

  @override
  String get versionRestored => 'Versión restaurada';

  @override
  String get deleteVersion => 'Eliminar versión';

  @override
  String deleteVersionConfirm(Object time) {
    return 'La versión del $time se eliminará permanentemente. No se puede deshacer.';
  }

  @override
  String get versionDeleted => 'Versión eliminada';

  @override
  String get tags => 'Etiquetas';

  @override
  String get addTag => 'Añadir etiqueta';

  @override
  String get tagName => 'Nombre de la etiqueta';

  @override
  String removeTag(Object name) {
    return 'Quitar la etiqueta $name';
  }

  @override
  String get copyDirectLink => 'Copiar enlace directo';

  @override
  String get directLinkConfirm =>
      'Al crear un enlace directo, este archivo queda accesible públicamente: cualquiera que tenga el enlace podrá descargarlo sin iniciar sesión.';

  @override
  String get directLinkNotAllowed =>
      'Tu grupo de usuarios no puede crear enlaces directos';

  @override
  String requestFailedCode(Object code) {
    return 'La solicitud falló (código: $code)';
  }

  @override
  String get sessionExpiredToast => 'La sesión caducó; vuelve a iniciar sesión';

  @override
  String get systemError => 'Error del sistema';

  @override
  String get musicPlayback => 'Reproducción de música';

  @override
  String get appName => 'CloudPavilion';

  @override
  String get remoteDownloadTask => 'Tarea de descarga remota';

  @override
  String get statusQueued => 'En cola';

  @override
  String get statusDownloading => 'Descargando';

  @override
  String get statusTransferring => 'Transfiriendo';

  @override
  String get statusSeeding => 'Compartiendo (seeding)';

  @override
  String get statusProcessing => 'Procesando';

  @override
  String get statusCompleted => 'Completado';

  @override
  String get statusFailed => 'Error';

  @override
  String get statusCancelled => 'Cancelado';

  @override
  String get statusUnknown => 'Estado desconocido';

  @override
  String get unknownError => 'Error desconocido';

  @override
  String get download => 'Descargar';

  @override
  String get share => 'Compartir';

  @override
  String get delete => 'Eliminar';

  @override
  String get more => 'Más';

  @override
  String get moreActions => 'Más acciones';

  @override
  String get rename => 'Renombrar';

  @override
  String get moveOrCopy => 'Mover / Copiar';

  @override
  String get details => 'Detalles';

  @override
  String get detailsSingleOnly =>
      'Selecciona un solo archivo para ver sus detalles';

  @override
  String get folderDownloadUnsupported =>
      'Todavía no se pueden descargar carpetas';

  @override
  String downloadsAddedPartial(int count, int failed, Object error) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count descargas añadidas',
      one: '1 descarga añadida',
    );
    return '$_temp0, $failed con error ($error)';
  }

  @override
  String downloadsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count descargas añadidas',
      one: '1 descarga añadida',
    );
    return '$_temp0';
  }

  @override
  String get deleteSelected => 'Eliminar selección';

  @override
  String trashItemsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Mover los $count elementos seleccionados a la papelera?',
      one: '¿Mover el elemento seleccionado a la papelera?',
    );
    return '$_temp0';
  }

  @override
  String get fileInUse => 'Archivo en uso';

  @override
  String get fileInUseMessage =>
      'Algunos archivos están en uso y no se pueden eliminar. Si eres el propietario, puedes forzar el desbloqueo y reintentar.';

  @override
  String deleteFailed(Object error) {
    return 'No se pudo eliminar: $error';
  }

  @override
  String fileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos',
      one: '1 archivo',
    );
    return '$_temp0';
  }

  @override
  String sharesCreatedPartial(int count, int failed, Object error) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count enlaces creados',
      one: '1 enlace creado',
    );
    return '$_temp0, $failed con error ($error). Copiado al portapapeles';
  }

  @override
  String sharesCreated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count enlaces creados y copiados',
      one: 'Enlace creado y copiado',
    );
    return '$_temp0';
  }

  @override
  String createShareFailed(Object error) {
    return 'No se pudo compartir: $error';
  }

  @override
  String get copy => 'Copiar';

  @override
  String get move => 'Mover';

  @override
  String get renameSingleOnly => 'Selecciona un solo archivo para renombrarlo';

  @override
  String get newName => 'Nombre nuevo';

  @override
  String renameFailed(Object error) {
    return 'No se pudo renombrar: $error';
  }

  @override
  String get moveIntoSelfError =>
      'No puedes mover un elemento dentro de sí mismo ni de sus subcarpetas';

  @override
  String get sameFolderError =>
      'La carpeta de destino es la misma que la de origen';

  @override
  String get passwordTooShort =>
      'La contraseña debe tener al menos 6 caracteres';

  @override
  String get passwordMismatch => 'Las contraseñas no coinciden';

  @override
  String get passwordChanged => 'Contraseña cambiada; vuelve a iniciar sesión';

  @override
  String passwordChangeFailed(Object error) {
    return 'No se pudo cambiar la contraseña: $error';
  }

  @override
  String get privacySecurity => 'Privacidad y seguridad';

  @override
  String get passwordSection => 'Contraseña';

  @override
  String get currentPassword => 'Contraseña actual';

  @override
  String get newPasswordHint => 'Contraseña nueva (mínimo 6 caracteres)';

  @override
  String get confirmNewPassword => 'Confirma la contraseña nueva';

  @override
  String get saving => 'Guardando…';

  @override
  String get saveNewPassword => 'Guardar contraseña';

  @override
  String get fingerprintProtection => 'Protección con huella';

  @override
  String get fingerprintForSwitch => 'Pedir huella al cambiar de cuenta';

  @override
  String get fingerprintDescription =>
      'Si lo activas, tendrás que verificar tu huella para cambiar de cuenta en «Administrar cuentas». Así nadie más podrá entrar en las cuentas guardadas en este dispositivo';

  @override
  String get noCacheToClear => 'No hay caché que borrar';

  @override
  String get clearCache => 'Borrar caché';

  @override
  String clearCacheConfirm(Object size) {
    return 'Se borrarán $size de caché (miniaturas, música guardada, etc.). Se volverá a cargar cuando haga falta. ¿Continuar?';
  }

  @override
  String get clear => 'Borrar';

  @override
  String cacheCleared(Object size) {
    return 'Caché borrada: $size';
  }

  @override
  String get myAccount => 'Mi cuenta';

  @override
  String get supportQrMessage =>
      'Si te gusta la app, puedes apoyarla escaneando el código';

  @override
  String get thanksForSupport => 'Gracias por tu apoyo';

  @override
  String get noNickname => 'Sin apodo';

  @override
  String get appearance => 'Apariencia';

  @override
  String get myShares => 'Mis enlaces';

  @override
  String get moreSettings => 'Más ajustes';

  @override
  String get projectPage => 'Página del proyecto';

  @override
  String get downloadPath => 'Carpeta de descargas';

  @override
  String get checkUpdates => 'Buscar actualizaciones';

  @override
  String get supportDeveloper => 'Apoyar al desarrollador';

  @override
  String get appearanceDescription => 'Elige el modo de visualización';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get followSystem => 'Según el sistema';

  @override
  String get downloadPathDescription =>
      'Elige dónde guardar los archivos descargados';

  @override
  String get systemDownloadFolder => 'Descargas del sistema';

  @override
  String get systemDownloadFolderDescription =>
      'Guarda los archivos en la carpeta Download del sistema';

  @override
  String get appFolder => 'Carpeta de la app';

  @override
  String get appFolderDescription =>
      'Crea la carpeta cloudreve en la raíz del teléfono para guardar las descargas';

  @override
  String get permissionRequired => 'Permiso necesario';

  @override
  String get allFilesPermissionMessage =>
      'Para guardar en /storage/emulated/0/cloudreve hay que activar el permiso «Acceso a todos los archivos». ¿Ir a los ajustes?';

  @override
  String get grantPermission => 'Dar permiso';

  @override
  String get logOut => 'Cerrar sesión';

  @override
  String get logOutConfirm =>
      '¿Seguro que quieres cerrar sesión?\nSe detendrán todas las tareas en curso, como subidas y descargas\nLos archivos sin conexión se borrarán de este dispositivo';

  @override
  String get avatarFallback => 'C';

  @override
  String get tabFiles => 'Archivos';

  @override
  String get tabCategories => 'Categorías';

  @override
  String get tabTransfers => 'Transferencias';

  @override
  String get tabAccount => 'Cuenta';

  @override
  String get images => 'Imágenes';

  @override
  String get videos => 'Vídeos';

  @override
  String get music => 'Música';

  @override
  String get documents => 'Docs';

  @override
  String get categoriesSubtitle => 'Filtra rápido por tipo de archivo';

  @override
  String get pullToRetry => 'desliza hacia abajo para reintentar';

  @override
  String loadFailed(Object error) {
    return 'No se pudo cargar: $error';
  }

  @override
  String get loadMoreFailedRetry => 'No se pudieron cargar más; reintenta';

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seleccionados',
      one: '1 seleccionado',
    );
    return '$_temp0';
  }

  @override
  String get selectAll => 'Todo';

  @override
  String get noFiles => 'No hay archivos';

  @override
  String get noFilesInCategory => 'Todavía no hay archivos en esta categoría';

  @override
  String get allFiles => 'Todos los archivos';

  @override
  String get sortDefault => 'Predeterminado';

  @override
  String get sortByName => 'Por nombre';

  @override
  String get sortBySize => 'Por tamaño';

  @override
  String get sortByModified => 'Por fecha de modificación';

  @override
  String get parallelUploads => 'Subidas simultáneas';

  @override
  String get parallelUploadsDescription =>
      'Tareas de subida a la vez (1~20); un valor mayor acelera la cola';

  @override
  String parallelUploadsValue(int count) {
    return '$count';
  }

  @override
  String get save => 'Guardar';

  @override
  String get transfersSubtitle => 'Tus descargas y subidas';

  @override
  String get noDownloads => 'No hay descargas';

  @override
  String get noDownloadsHint =>
      'Elige archivos en «Archivos» para empezar a descargar';

  @override
  String get noUploads => 'No hay subidas';

  @override
  String get noUploadsHint => 'Toca subir en «Archivos» para empezar';

  @override
  String downloadFailed(Object error) {
    return 'Error al descargar: $error';
  }

  @override
  String get pause => 'Pausar';

  @override
  String get resume => 'Reanudar';

  @override
  String nameConflictMessage(String name) {
    return '«$name» ya existe. Al reemplazar se sube una versión nueva; la anterior se conserva si el historial de versiones está activado.';
  }

  @override
  String nameConflictFolderMessage(String name) {
    return '«$name» ya existe como carpeta o acceso directo, así que no se puede reemplazar.';
  }

  @override
  String get replaceFile => 'Reemplazar';

  @override
  String get keepBoth => 'Conservar ambos';

  @override
  String get skipFile => 'Omitir';

  @override
  String applyToAll(int count) {
    return 'Aplicar a los $count conflictos';
  }

  @override
  String get uploadNameConflict =>
      'El nombre está ocupado o el archivo cambió en el servidor. Reanuda para elegir qué hacer';

  @override
  String get uploadCompleted => 'Subida completada';

  @override
  String uploadFailed(Object error) {
    return 'Error al subir: $error';
  }

  @override
  String get pausedRestart => 'En pausa: al reanudar empieza de nuevo';

  @override
  String pausedProgress(Object done, Object total) {
    return 'En pausa: $done / $total';
  }

  @override
  String pausedAmount(Object done) {
    return 'En pausa: $done';
  }

  @override
  String get paused => 'En pausa';

  @override
  String get clearHistory => 'Vaciar historial';

  @override
  String get clearHistoryConfirm =>
      '¿Borrar todos los registros terminados, incluidos los fallidos y cancelados? Las tareas en curso no se borrarán.';

  @override
  String get emptyAction => 'Vaciar';

  @override
  String get emptyFolder => 'Aquí no hay nada';

  @override
  String get emptyFolderHint => 'Sube tu primer archivo para empezar';

  @override
  String get uploadFiles => 'Subir archivos';

  @override
  String get uploadFolder => 'Subir carpeta';

  @override
  String unreadableSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos no se pudieron leer y se omitieron',
      one: '1 elemento no se pudo leer y se omitió',
    );
    return '$_temp0';
  }

  @override
  String get quickActions => 'Acciones rápidas';

  @override
  String get newFolder => 'Nueva carpeta';

  @override
  String get newFile => 'Nuevo archivo';

  @override
  String get remoteDownload => 'Descarga remota';

  @override
  String get myFiles => 'Mis archivos';

  @override
  String get pleaseRetry => 'reintenta';

  @override
  String loadMoreFailed(Object error) {
    return 'No se pudieron cargar más: $error';
  }

  @override
  String folderWithTime(Object time) {
    return 'Carpeta · $time';
  }

  @override
  String get compressToZip => 'Comprimir en ZIP';

  @override
  String get extract => 'Extraer';

  @override
  String extractConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '¿Extraer los $count archivos comprimidos seleccionados en la carpeta elegida?',
      one: '¿Extraer el archivo comprimido seleccionado en la carpeta elegida?',
    );
    return '$_temp0';
  }

  @override
  String get extractTo => 'Extraer en';

  @override
  String get extractHere => 'Extraer aquí';

  @override
  String extractTask(Object name) {
    return 'Extraer $name';
  }

  @override
  String get extractStarted =>
      'Extracción iniciada en segundo plano; te avisaremos al terminar';

  @override
  String get downloadAsZip => 'Descargar como ZIP';

  @override
  String downloadAsZipConfirm(Object name) {
    return '¿Comprimir «$name» en ZIP y descargarlo automáticamente?';
  }

  @override
  String get zipDownloadStarted =>
      'Compresión iniciada; la descarga empezará al terminar';

  @override
  String get zipFailedRetry => 'No se pudo comprimir; inténtalo más tarde';

  @override
  String downloadStartedZip(Object name) {
    return 'Descargando $name.zip';
  }

  @override
  String zipDownloadFailed(Object error) {
    return 'No se pudo descargar el ZIP: $error';
  }

  @override
  String get archiveIncomplete => 'El servidor no entregó un ZIP completo';

  @override
  String get compressTo => 'Comprimir en';

  @override
  String get compressHere => 'Comprimir aquí';

  @override
  String get zipName => 'Nombre del ZIP';

  @override
  String compressTask(Object name) {
    return 'Comprimir $name';
  }

  @override
  String compressFailed(Object error) {
    return 'No se pudo iniciar la compresión: $error';
  }

  @override
  String get compressStarted =>
      'Compresión iniciada en segundo plano; te avisaremos al terminar';

  @override
  String get folderName => 'Nombre de la carpeta';

  @override
  String createFolderFailed(Object error) {
    return 'No se pudo crear la carpeta: $error';
  }

  @override
  String uploadsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count subidas añadidas',
      one: '1 subida añadida',
    );
    return '$_temp0. Mira el progreso en «Transferencias»';
  }

  @override
  String get fileNameHint => 'Nombre del archivo (p. ej. notas.txt)';

  @override
  String get defaultFileName => 'Nuevo archivo.txt';

  @override
  String createFileFailed(Object error) {
    return 'No se pudo crear el archivo: $error';
  }

  @override
  String itemCreated(Object name) {
    return '«$name» creado';
  }

  @override
  String get searchFiles => 'Buscar archivos';

  @override
  String get searchPrompt => 'Escribe para buscar archivos';

  @override
  String get searchPromptHint => 'Busca en todos los archivos de este servidor';

  @override
  String get recentSearches => 'Búsquedas recientes';

  @override
  String get noSearchResults => 'No se encontraron archivos';

  @override
  String get noSearchResultsHint => 'Prueba con otra palabra';

  @override
  String linkCopied(Object url) {
    return 'Enlace copiado: $url';
  }

  @override
  String get deleteShare => 'Eliminar enlace';

  @override
  String deleteShareConfirm(Object name) {
    return '¿Eliminar el enlace compartido de «$name»?';
  }

  @override
  String get shareDeleted => 'Enlace eliminado';

  @override
  String get shareExpired => 'Caducado';

  @override
  String get shareNoExpiry => 'Sin caducidad';

  @override
  String shareExpiresOn(Object year, Object month, Object day) {
    return 'Hasta $day/$month/$year';
  }

  @override
  String downloadsRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Quedan $count descargas',
      one: 'Queda 1 descarga',
    );
    return '$_temp0';
  }

  @override
  String downloadsMade(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count descargas',
      one: '1 descarga',
    );
    return '$_temp0';
  }

  @override
  String get editShare => 'Editar enlace';

  @override
  String get accessPasswordReadOnly =>
      'La contraseña de acceso no se puede cambiar';

  @override
  String get expiry => 'Caducidad';

  @override
  String get expiryNever => 'Nunca';

  @override
  String get expiryOneDay => '1 día';

  @override
  String get expirySevenDays => '7 días';

  @override
  String get expiryThirtyDays => '30 días';

  @override
  String get expireAfterDownloads => 'Caducar tras las descargas';

  @override
  String get downloadLimit => 'Descargas permitidas';

  @override
  String get downloadLimitHint => 'Caduca al alcanzar el límite';

  @override
  String loadShareFailed(Object error) {
    return 'No se pudieron obtener los datos del enlace: $error';
  }

  @override
  String get shareUnavailable =>
      'El enlace caducó o el archivo ya no está disponible; elimínalo y crea otro';

  @override
  String get shareSourceMissing =>
      'No se pudo editar: no se encontró el archivo de origen';

  @override
  String get shareUpdated => 'Enlace actualizado';

  @override
  String editFailed(Object error) {
    return 'No se pudo editar: $error';
  }

  @override
  String get allShares => 'Todos los enlaces';

  @override
  String get sortByTime => 'Por fecha';

  @override
  String get sortByViews => 'Por visitas';

  @override
  String get sortByExpired => 'Por caducidad';

  @override
  String get noShares => 'No hay enlaces compartidos';

  @override
  String get noSharesHint =>
      'Mantén pulsado un archivo en «Archivos» para compartirlo';

  @override
  String visitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count visitas',
      one: '1 visita',
    );
    return '$_temp0';
  }

  @override
  String get copyLink => 'Copiar enlace';

  @override
  String restoreFailed(Object error) {
    return 'No se pudo restaurar: $error';
  }

  @override
  String itemRestored(Object name) {
    return '«$name» restaurado';
  }

  @override
  String get deleteForever => 'Eliminar para siempre';

  @override
  String deleteForeverConfirm(Object name) {
    return '¿Eliminar «$name» para siempre? Esta acción no se puede deshacer';
  }

  @override
  String itemDeletedForever(Object name) {
    return '«$name» eliminado para siempre';
  }

  @override
  String get emptyTrash => 'Vaciar papelera';

  @override
  String emptyTrashConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Eliminar para siempre los $count elementos de la papelera?',
      one: '¿Eliminar para siempre el único elemento de la papelera?',
    );
    return '$_temp0 Esta acción no se puede deshacer';
  }

  @override
  String get trashEmptied => 'Papelera vaciada';

  @override
  String get trash => 'Papelera';

  @override
  String get sortByDeleted => 'Por fecha de eliminación';

  @override
  String get trashIsEmpty => 'La papelera está vacía';

  @override
  String get trashIsEmptyHint =>
      'Los archivos eliminados llegan aquí y se borran a los 30 días';

  @override
  String get offlineTitle => 'Disponibles sin conexión';

  @override
  String get offlineKeep => 'Disponible sin conexión';

  @override
  String get offlineRemove => 'Quitar copia sin conexión';

  @override
  String get offlineDownloading => 'Descargando para usar sin conexión…';

  @override
  String get offlineReady => 'Disponible sin conexión';

  @override
  String get offlinePending =>
      'Aún no se pudo descargar; se volverá a intentar';

  @override
  String get offlineFoldersIgnored =>
      'Las carpetas no se pueden guardar sin conexión, solo archivos';

  @override
  String get offlineKeptEdits =>
      'Tiene cambios sin subir: la copia local se conserva hasta que se suban';

  @override
  String get offlineEmpty => 'No hay archivos sin conexión';

  @override
  String get offlineEmptyHint =>
      'Elige «Disponible sin conexión» en un archivo para abrirlo sin internet';

  @override
  String get offlineNotDownloaded => 'Aún sin descargar';

  @override
  String get offlineGone => 'Ya no está en la nube';

  @override
  String get offlineCannotOpen =>
      'Este tipo de archivo no se puede abrir sin conexión en este dispositivo';

  @override
  String get logIn => 'Iniciar sesión';

  @override
  String get serverAddress => 'Dirección del servidor';

  @override
  String get email => 'Correo';

  @override
  String get emailHint => 'Correo electrónico';

  @override
  String get password => 'Contraseña';

  @override
  String get passwordHint => 'Tu contraseña';

  @override
  String get showPassword => 'Mostrar contraseña';

  @override
  String get hidePassword => 'Ocultar contraseña';

  @override
  String movedToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos movidos a la papelera',
      one: '1 elemento movido a la papelera',
    );
    return '$_temp0';
  }

  @override
  String get view => 'Ver';

  @override
  String get restore => 'Restaurar';

  @override
  String itemsRestored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos restaurados',
      one: '1 elemento restaurado',
    );
    return '$_temp0';
  }

  @override
  String itemsDeletedForever(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos eliminados para siempre',
      one: '1 elemento eliminado para siempre',
    );
    return '$_temp0';
  }

  @override
  String deleteForeverManyConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Eliminar $count elementos para siempre?',
      one: '¿Eliminar 1 elemento para siempre?',
    );
    return '$_temp0 Esta acción no se puede deshacer';
  }

  @override
  String get manageAccounts => 'Administrar cuentas';

  @override
  String get logInWithBrowser => 'Entrar con passkey (navegador)';

  @override
  String get browserLoginDone => 'Listo. Ya puedes volver a la app.';

  @override
  String get emailRequired => 'Escribe tu correo';

  @override
  String get passwordRequired => 'Escribe tu contraseña';

  @override
  String get forgotPassword => '¿Olvidaste tu contraseña?';

  @override
  String get createAccount => 'Crear cuenta';

  @override
  String get registerDisabled => 'Este sitio no permite registrarse';

  @override
  String get accountCreated => 'Cuenta creada. Ya puedes iniciar sesión';

  @override
  String get activationEmailSent =>
      'Te enviamos un correo para activar tu cuenta';

  @override
  String get emailInUse => 'Ese correo ya está registrado';

  @override
  String get resetEmailSent =>
      'Te enviamos un correo para restablecer la contraseña';

  @override
  String get passwordConfirm => 'Confirmar contraseña';

  @override
  String get searchContent => 'Buscar en el contenido';

  @override
  String get openInOffice => 'Abrir con Office';

  @override
  String get officeUnavailable =>
      'El editor online del sitio no está disponible para este archivo';

  @override
  String get captchaHint => 'Código de la imagen';

  @override
  String get captchaRequired => 'Escribe los caracteres de la imagen';

  @override
  String get captchaImageLabel => 'Imagen captcha; púlsala para cambiarla';

  @override
  String get captchaLoadFailed => 'No se pudo cargar la imagen.';

  @override
  String get captchaUnsupported =>
      'Este sitio usa un tipo de captcha que la app no admite';

  @override
  String get twoFactorTitle => 'Verificación en dos pasos';

  @override
  String get twoFactorHint => 'Código de 6 dígitos';

  @override
  String get twoFactorWrongCode => 'Código incorrecto, inténtalo de nuevo';

  @override
  String get wrongCredentials => 'Correo o contraseña incorrectos';

  @override
  String get invalidInput => 'Datos no válidos';

  @override
  String requestFailedStatus(Object status) {
    return 'La solicitud falló ($status)';
  }

  @override
  String get connectTimeout => 'Se agotó el tiempo de conexión; revisa tu red';

  @override
  String get responseTimeout =>
      'El servidor tardó demasiado; inténtalo más tarde';

  @override
  String get connectionFailedCheckServer =>
      'Sin conexión; revisa la dirección del servidor y tu red';

  @override
  String get networkRequestFailed => 'Falló la solicitud de red; reintenta';

  @override
  String operationFailed(Object error) {
    return 'La operación falló: $error';
  }

  @override
  String get serverConfigError => 'La configuración del servidor no es válida';

  @override
  String get accountManagement => 'Administrar cuentas';

  @override
  String get noAccounts => 'Todavía no hay cuentas vinculadas';

  @override
  String get noAccountsHint => 'Toca + arriba a la derecha para añadir una';

  @override
  String get deleteAccount => 'Eliminar cuenta';

  @override
  String deleteAccountConfirm(Object name) {
    return '¿Quitar de este dispositivo la sesión guardada de «$name»?\nPara volver a entrar tendrás que escribir la contraseña.';
  }

  @override
  String get accountDeleted => 'Cuenta eliminada';

  @override
  String get accountMissingCredentials =>
      'Faltan los datos de acceso de esta cuenta; vuelve a iniciar sesión';

  @override
  String get fingerprintSwitchPrompt =>
      'Verifica tu huella para cambiar de cuenta';

  @override
  String trashSongsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Mover las $count canciones seleccionadas a la papelera?',
      one: '¿Mover la canción seleccionada a la papelera?',
    );
    return '$_temp0';
  }

  @override
  String itemsDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos eliminados',
      one: '1 elemento eliminado',
    );
    return '$_temp0';
  }

  @override
  String get nothingPlaying => 'No hay nada en reproducción';

  @override
  String get nothingPlayingHint =>
      'Elige una canción en «Archivos» para empezar';

  @override
  String get musicPlayer => 'Reproductor de música';

  @override
  String get retry => 'Reintentar';

  @override
  String get repeatAll => 'Repetir lista';

  @override
  String get repeatOne => 'Repetir canción';

  @override
  String get playInOrder => 'En orden';

  @override
  String get playlist => 'Lista de reproducción';

  @override
  String get longPressMultiSelect => 'Mantén pulsado para elegir varias';

  @override
  String get saved => 'Guardado';

  @override
  String saveFailed(Object error) {
    return 'No se pudo guardar: $error';
  }

  @override
  String downloadStarted(Object name) {
    return 'Descargando $name';
  }

  @override
  String shareLinkCopied(Object url) {
    return 'Enlace compartido copiado: $url';
  }

  @override
  String trashItemConfirm(Object name) {
    return '¿Mover «$name» a la papelera?';
  }

  @override
  String get fontSize => 'Letra';

  @override
  String get lineSpacing => 'Interlineado';

  @override
  String get spacingCompact => 'Compacto';

  @override
  String get spacingNormal => 'Normal';

  @override
  String get spacingWide => 'Amplio';

  @override
  String get renamed => 'Renombrado';

  @override
  String get enterNewName => 'Escribe el nombre nuevo';

  @override
  String get previewUnsupported =>
      'Este archivo se abre con otra aplicación de tu dispositivo. Los cambios que guardes se subirán a la nube al volver aquí';

  @override
  String get openWithApp => 'Abrir con otra aplicación';

  @override
  String get openFailed =>
      'No se pudo abrir. Comprueba tu conexión y que tengas una aplicación para este tipo de archivo';

  @override
  String get textLoadFailed => 'No se pudo cargar el texto';

  @override
  String get enterContent => 'Escribe aquí…';

  @override
  String get edit => 'Editar';

  @override
  String get moveTo => 'Mover a';

  @override
  String get moveHere => 'Mover aquí';

  @override
  String get noSubfolders => 'Esta carpeta no tiene subcarpetas';

  @override
  String get copyTo => 'Copiar a';

  @override
  String get parentFolder => 'Subir un nivel';

  @override
  String get copyHere => 'Copiar aquí';

  @override
  String get loadFailedPullToRetry =>
      'No se pudo cargar; desliza hacia abajo para reintentar';

  @override
  String get cancelDownload => 'Cancelar descarga';

  @override
  String cancelRemoteDownloadConfirm(Object name) {
    return '¿Cancelar la descarga remota de «$name»?';
  }

  @override
  String itemCancelled(Object name) {
    return '«$name» cancelado';
  }

  @override
  String get tryAgainLater => 'inténtalo más tarde';

  @override
  String cancelFailed(Object error) {
    return 'No se pudo cancelar: $error';
  }

  @override
  String get noRemoteDownloads => 'No hay descargas remotas';

  @override
  String get noRemoteDownloadsHint =>
      'Toca el icono de arriba a la derecha y pega un enlace para descargarlo en tu nube';

  @override
  String get inProgress => 'En curso';

  @override
  String completedSize(Object size) {
    return 'Completado · $size';
  }

  @override
  String failedReason(Object reason) {
    return 'Error: $reason';
  }

  @override
  String get downloadTo => 'Descargar en';

  @override
  String get chooseThisFolder => 'Elegir esta carpeta';

  @override
  String get enterAtLeastOneLink => 'Escribe al menos un enlace';

  @override
  String remoteDownloadsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count descargas remotas añadidas',
      one: '1 descarga remota añadida',
    );
    return '$_temp0. Te avisaremos al terminar';
  }

  @override
  String get remoteDownloadStarted =>
      'Descarga remota iniciada en segundo plano; te avisaremos al terminar';

  @override
  String remoteDownloadName(Object name) {
    return 'Descarga remota «$name»';
  }

  @override
  String createFailed(Object error) {
    return 'No se pudo crear: $error';
  }

  @override
  String get newRemoteDownload => 'Nueva descarga remota';

  @override
  String get remoteDownloadDescription =>
      'El servidor descarga los enlaces en tu nube; admite http, magnet, BT, etc.';

  @override
  String get downloadLinks => 'Enlaces de descarga';

  @override
  String get downloadLinksHint => 'Escribe los enlaces, uno por línea';

  @override
  String get change => 'Cambiar';

  @override
  String get create => 'Crear';

  @override
  String get createShare => 'Compartir enlace';

  @override
  String get accessPassword => 'Contraseña de acceso';

  @override
  String get accessPasswordHint => 'Vacía para que sea público';

  @override
  String get playbackFailed =>
      'No se pudo reproducir; revisa tu red y reintenta';

  @override
  String get audioLoadFailed =>
      'No se pudo cargar el audio; revisa tu red y reintenta';

  @override
  String get notLoggedIn => 'No has iniciado sesión';

  @override
  String get refreshTokenMissing => 'Falta el token de renovación de la sesión';

  @override
  String get refreshTokenFailed => 'No se pudo renovar la sesión';

  @override
  String downloadInterruptedProgress(Object size) {
    return 'Descarga interrumpida ($size MB descargados; puedes reanudarla)';
  }

  @override
  String get downloadInterrupted => 'Descarga interrumpida';

  @override
  String get allFilesPermissionNeeded =>
      'Activa «Acceso a todos los archivos» para guardar en /storage/emulated/0/cloudreve';

  @override
  String get cannotCreateAppFolder =>
      'No se pudo crear la carpeta de descargas /storage/emulated/0/cloudreve';

  @override
  String itemDownloadFailed(Object name, Object error) {
    return 'Error al descargar «$name»: $error';
  }

  @override
  String get cannotCreateDownloadFolder =>
      'No se pudo crear la carpeta de descargas';

  @override
  String get networkError => 'Error de red';

  @override
  String get saveFileFailed => 'No se pudo guardar el archivo';

  @override
  String get saveToSystemFolderFailed =>
      'No se pudo guardar en la carpeta de descargas del sistema';

  @override
  String get sessionExpired => 'La sesión caducó; vuelve a iniciar sesión';

  @override
  String get networkTimeout => 'Se agotó el tiempo de espera';

  @override
  String get certificateFailed => 'Falló la verificación del certificado';

  @override
  String get invalidServerResponse => 'Respuesta no válida del servidor';

  @override
  String get connectionFailed => 'No se pudo conectar';

  @override
  String get fileAlreadyExists =>
      'Ya existe un archivo con ese nombre en el destino';

  @override
  String alreadyLatestVersion(Object version) {
    return 'Ya tienes la última versión (v$version)';
  }

  @override
  String get checkUpdatesFailed =>
      'No se pudieron buscar actualizaciones; inténtalo más tarde';

  @override
  String newVersionFound(Object version) {
    return 'Nueva versión v$version';
  }

  @override
  String currentVersion(Object version) {
    return 'Versión actual v$version';
  }

  @override
  String get remindLater => 'Más tarde';

  @override
  String get updateNow => 'Actualizar';

  @override
  String uploadInterruptedProgress(Object size) {
    return 'Subida interrumpida ($size MB subidos; puedes reanudarla)';
  }

  @override
  String get uploadInterrupted => 'Subida interrumpida';

  @override
  String uploadErrorProgress(Object error, Object sent, Object total) {
    return '$error ($sent/$total MB subidos; puedes reanudarla)';
  }

  @override
  String itemUploadFailed(Object name, Object error) {
    return 'Error al subir «$name»: $error';
  }

  @override
  String get backgroundTask => 'Tarea en segundo plano';

  @override
  String taskCompleted(Object name) {
    return '$name: completado';
  }

  @override
  String taskStatusUnknown(Object name) {
    return '$name: estado desconocido; compruébalo más tarde';
  }

  @override
  String taskFailed(Object name) {
    return '$name: error';
  }

  @override
  String copyFailed(Object error) {
    return 'No se pudo copiar: $error';
  }

  @override
  String moveFailed(Object error) {
    return 'No se pudo mover: $error';
  }

  @override
  String itemsCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos copiados',
      one: '1 elemento copiado',
    );
    return '$_temp0';
  }

  @override
  String itemsMoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos movidos',
      one: '1 elemento movido',
    );
    return '$_temp0';
  }

  @override
  String get tabDownloads => 'Descargas';

  @override
  String get tabUploads => 'Subidas';

  @override
  String get tabComputer => 'Computer';

  @override
  String get computerEmpty => 'Aún no hay carpetas sincronizadas';

  @override
  String get computerEmptyHint =>
      'Elige carpetas en la app de Linux o Windows y aparecerán aquí';

  @override
  String get syncFolders => 'Carpetas sincronizadas';

  @override
  String get syncFoldersHint =>
      'Lo que cambies en estas carpetas se refleja en Cloudreve y viceversa. Los cambios tardan alrededor de un minuto.';

  @override
  String get advancedOptions => 'Opciones avanzadas';

  @override
  String get autostart => 'Iniciar al encender';

  @override
  String get autostartHint => 'Abre la app cuando inicias sesión en el equipo';

  @override
  String get startHidden => 'Inicio oculto';

  @override
  String get startHiddenHint => 'Al encender, arranca sin mostrar la ventana';

  @override
  String get quit => 'Salir';

  @override
  String get keepRunning => 'Seguir en segundo plano';

  @override
  String get keepRunningHint =>
      'Al cerrar la ventana, la app sigue abierta y sincronizando. Para verla o salir del todo, usa su icono en la bandeja del sistema';

  @override
  String editsUploaded(Object name) {
    return 'Cambios de «$name» guardados en la nube';
  }

  @override
  String editsUploadFailed(Object name) {
    return 'No se pudieron subir los cambios de «$name»; se reintentará';
  }

  @override
  String get syncAddFolder => 'Añadir carpeta';

  @override
  String get syncNow => 'Sincronizar ahora';

  @override
  String get syncPending => 'Pendiente de sincronizar';

  @override
  String get syncChecking => 'Buscando cambios…';

  @override
  String syncProgress(int done, int total) {
    return 'Sincronizando $done de $total';
  }

  @override
  String syncUpToDate(String time) {
    return 'Sincronizada a las $time';
  }

  @override
  String get syncStop => 'Dejar de sincronizar';

  @override
  String syncStopConfirm(String path) {
    return '«$path» dejará de sincronizarse. Los archivos se conservan en este equipo y en Cloudreve.';
  }

  @override
  String syncAddFailed(String error) {
    return 'No se pudo añadir la carpeta: $error';
  }

  @override
  String get syncRootNotAllowed => 'No se puede sincronizar un disco completo';

  @override
  String syncFolderOverlap(String path) {
    return 'Se solapa con una carpeta ya sincronizada: $path';
  }

  @override
  String get syncFolderUnavailable =>
      'La carpeta no está disponible o fue reemplazada. Si está bien, quítala y vuelve a añadirla';

  @override
  String get syncChangedMeanwhile =>
      'Cambió durante la sincronización; se reintentará';

  @override
  String get syncTypeClash =>
      'Hay un archivo y una carpeta con el mismo nombre';

  @override
  String get syncConflictTag => 'conflicto';

  @override
  String get syncExclude => 'Exclusiones';

  @override
  String get syncExcludeHint => 'Nombres separados por comas';

  @override
  String get syncExcludeInvalid => 'Escribe solo nombres, sin / ni \\';

  @override
  String syncPaused(int count) {
    return 'En pausa: esta sincronización eliminaría $count archivos';
  }

  @override
  String get syncDeleteFiles => 'Eliminar archivos';

  @override
  String syncDeleteConfirm(int count, Object path) {
    return 'Se eliminarán $count archivos de «$path», en este equipo o en Cloudreve. Comprueba que sea lo que quieres.';
  }

  @override
  String get open => 'Abrir';

  @override
  String get newItem => 'Nuevo';

  @override
  String get refresh => 'Actualizar';

  @override
  String get changeView => 'Cambiar vista';

  @override
  String get columnName => 'Nombre';

  @override
  String get detailsHint => 'Selecciona un archivo para ver sus detalles';

  @override
  String storageUsage(String used, String total) {
    return '$used de $total';
  }

  @override
  String get previousFile => 'Anterior';

  @override
  String get nextFile => 'Siguiente';

  @override
  String get waitingWifi => 'Esperando WiFi';

  @override
  String get wifiOnly => 'Transferir solo con WiFi';

  @override
  String get uploadTo => 'Subir a';

  @override
  String get uploadHere => 'Subir aquí';

  @override
  String get filterAll => 'Todo';

  @override
  String get searchInFolder => 'Solo en esta carpeta';

  @override
  String dropToUpload(String folder) {
    return 'Suelta para subir a $folder';
  }

  @override
  String get dropFoldersSkipped =>
      'Las carpetas todavía no se pueden arrastrar';

  @override
  String get tabGallery => 'Galería';

  @override
  String get backupOff => 'Respaldo desactivado: toca para configurarlo';

  @override
  String backupOn(int count, String folder) {
    return 'Respaldo activado · $count álbumes → $folder';
  }

  @override
  String get galleryEmpty => 'No hay fotos ni vídeos';

  @override
  String get backupForegroundOnly => 'En iOS solo respalda con la app abierta.';

  @override
  String get galleryDesc => 'Fotos y vídeos de este teléfono';

  @override
  String get galleryView => 'Vista';

  @override
  String get viewDay => 'Día';

  @override
  String get viewCompact => 'Día compacto';

  @override
  String get viewMonth => 'Mes';

  @override
  String get viewYear => 'Año';

  @override
  String get galleryAdvanced => 'Avanzado';

  @override
  String get galleryInNav => 'Mostrar en la barra de navegación';

  @override
  String gallerySelected(int count) {
    return '$count seleccionados';
  }

  @override
  String get galleryShare => 'Compartir';

  @override
  String get galleryDetails => 'Detalles';

  @override
  String get galleryDelete => 'Eliminar del teléfono';

  @override
  String galleryDeleteBody(int count) {
    return 'Se eliminarán $count elementos de este teléfono. La app no comprueba que las copias sigan en la nube.';
  }

  @override
  String galleryNotBackedUp(int count) {
    return '$count no están respaldados: se perderán.';
  }

  @override
  String get backedUp => 'Respaldado';

  @override
  String get notBackedUp => 'Sin respaldar';

  @override
  String get backupBusy => 'Ya hay un respaldo en curso';

  @override
  String get backupWaitingWifi => 'Esperando WiFi para respaldar';

  @override
  String get galleryActionFailed => 'No se pudo completar la acción';

  @override
  String get photoBackup => 'Respaldo de fotos';

  @override
  String get backupHint =>
      'Sube fotos y vídeos de los álbumes elegidos. Nunca borra nada.';

  @override
  String get backupDestination => 'Carpeta de destino';

  @override
  String get backupNow => 'Respaldar ahora';

  @override
  String backupUploaded(int count) {
    return '$count subidos en esta ejecución';
  }

  @override
  String get backupPermissionHint =>
      'Permite el acceso a fotos y vídeos para respaldarlos';

  @override
  String get addShareLink => 'Añadir enlace compartido';

  @override
  String get shareLinkHint => 'Pega el enlace que te enviaron';

  @override
  String get invalidShareLink => 'No es un enlace compartido válido';

  @override
  String get wrongSharePassword => 'Contraseña del enlace incorrecta';

  @override
  String shortcutCreated(Object name) {
    return 'Acceso directo a «$name» creado';
  }

  @override
  String get shortcut => 'Acceso directo';

  @override
  String get shortcutUnsupported => 'No disponible para accesos directos';

  @override
  String get autoUpdate => 'Actualización automática';

  @override
  String get restartNow => 'Reiniciar ahora';

  @override
  String get updateOnClose => 'La actualización se instalará al cerrar la app';

  @override
  String get updateFailed => 'No se pudo actualizar; descárgala manualmente';

  @override
  String get addAccount => 'Añadir cuenta';

  @override
  String get transferSettings => 'Ajustes de transferencia';

  @override
  String get selectSongs => 'Seleccionar canciones';

  @override
  String get playbackSpeed => 'Velocidad de reproducción';

  @override
  String get pinFolder => 'Añadir a favoritas';

  @override
  String get unpinFolder => 'Quitar de favoritas';

  @override
  String get pinnedFolders => 'Favoritas';

  @override
  String get folderPinned => 'Añadida a favoritas';

  @override
  String get folderUnpinned => 'Quitada de favoritas';

  @override
  String get jumpToDate => 'Ir a una fecha';

  @override
  String get appLock => 'Bloquear la app';

  @override
  String get appLockDescription =>
      'Pide la huella o el bloqueo del dispositivo al abrir la app y al volver después de 2 minutos';

  @override
  String get appLockPrompt => 'Verifica tu identidad para continuar';

  @override
  String get unlock => 'Desbloquear';

  @override
  String get twoFASection => 'Verificación de dos factores';

  @override
  String get enabled2FA => 'Habilitada';

  @override
  String get disabled2FA => 'Deshabilitada';

  @override
  String get enable2FA => 'Activar verificación de dos factores';

  @override
  String get disable2FA => 'Desactivar verificación de dos factores';

  @override
  String get scan2FA =>
      'Escanea el código con tu app de autenticación (o copia la clave) y escribe el código de 6 dígitos.';

  @override
  String get twoFACode => 'Código de 6 dígitos';

  @override
  String get passkeySection => 'Clave de acceso';

  @override
  String get addPasskey => 'Agregar nueva credencial (en la web)';

  @override
  String get deletePasskey => 'Eliminar clave de acceso';

  @override
  String passkeyCreated(String date) {
    return 'Creada: $date';
  }

  @override
  String passkeyUsed(String date) {
    return 'Último uso: $date';
  }

  @override
  String get passkeyNeverUsed => 'Nunca usada';

  @override
  String get needsPasswordLogin =>
      'Para cambiar esto, inicia sesión con contraseña o usa la web.';

  @override
  String get changePassword => 'Cambiar contraseña';

  @override
  String get loading => 'Cargando';

  @override
  String get executableNotRun =>
      'No se ejecutan programas desde la app; se abrió su carpeta';

  @override
  String get insecureSiteTitle => 'Conexión sin cifrar';

  @override
  String get insecureSiteWarning =>
      'Esta dirección usa http://. Tu contraseña y tus archivos podrían ser leídos por otros en la red.';
}
