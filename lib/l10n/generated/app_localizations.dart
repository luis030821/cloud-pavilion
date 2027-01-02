import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('zh')
  ];

  /// No description provided for @languageName.
  ///
  /// In es, this message translates to:
  /// **'Español'**
  String get languageName;

  /// No description provided for @language.
  ///
  /// In es, this message translates to:
  /// **'Idioma'**
  String get language;

  /// No description provided for @languageDescription.
  ///
  /// In es, this message translates to:
  /// **'Elige el idioma de la app'**
  String get languageDescription;

  /// No description provided for @uploadSessionFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo crear la sesión de subida'**
  String get uploadSessionFailed;

  /// No description provided for @requestFailed.
  ///
  /// In es, this message translates to:
  /// **'La solicitud falló'**
  String get requestFailed;

  /// No description provided for @used.
  ///
  /// In es, this message translates to:
  /// **'Usado'**
  String get used;

  /// No description provided for @storageSpace.
  ///
  /// In es, this message translates to:
  /// **'Almacenamiento'**
  String get storageSpace;

  /// No description provided for @usedSpace.
  ///
  /// In es, this message translates to:
  /// **'Espacio usado'**
  String get usedSpace;

  /// No description provided for @totalCapacity.
  ///
  /// In es, this message translates to:
  /// **'Capacidad total'**
  String get totalCapacity;

  /// No description provided for @freeSpace.
  ///
  /// In es, this message translates to:
  /// **'Espacio libre'**
  String get freeSpace;

  /// No description provided for @updatedAt.
  ///
  /// In es, this message translates to:
  /// **'Actualizado: {time}'**
  String updatedAt(Object time);

  /// No description provided for @cancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get cancel;

  /// No description provided for @ok.
  ///
  /// In es, this message translates to:
  /// **'Aceptar'**
  String get ok;

  /// No description provided for @sortBy.
  ///
  /// In es, this message translates to:
  /// **'Ordenar por'**
  String get sortBy;

  /// No description provided for @switchToAscending.
  ///
  /// In es, this message translates to:
  /// **'Cambiar a orden ascendente'**
  String get switchToAscending;

  /// No description provided for @switchToDescending.
  ///
  /// In es, this message translates to:
  /// **'Cambiar a orden descendente'**
  String get switchToDescending;

  /// No description provided for @loadDetailsFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron obtener los detalles'**
  String get loadDetailsFailed;

  /// No description provided for @type.
  ///
  /// In es, this message translates to:
  /// **'Tipo'**
  String get type;

  /// No description provided for @folder.
  ///
  /// In es, this message translates to:
  /// **'Carpeta'**
  String get folder;

  /// No description provided for @fileOfType.
  ///
  /// In es, this message translates to:
  /// **'Archivo {ext}'**
  String fileOfType(Object ext);

  /// No description provided for @file.
  ///
  /// In es, this message translates to:
  /// **'Archivo'**
  String get file;

  /// No description provided for @size.
  ///
  /// In es, this message translates to:
  /// **'Tamaño'**
  String get size;

  /// No description provided for @createdTime.
  ///
  /// In es, this message translates to:
  /// **'Creado'**
  String get createdTime;

  /// No description provided for @modifiedTime.
  ///
  /// In es, this message translates to:
  /// **'Modificado'**
  String get modifiedTime;

  /// No description provided for @path.
  ///
  /// In es, this message translates to:
  /// **'Ruta'**
  String get path;

  /// No description provided for @shareStatus.
  ///
  /// In es, this message translates to:
  /// **'Uso compartido'**
  String get shareStatus;

  /// No description provided for @shared.
  ///
  /// In es, this message translates to:
  /// **'Compartido'**
  String get shared;

  /// No description provided for @notShared.
  ///
  /// In es, this message translates to:
  /// **'No compartido'**
  String get notShared;

  /// No description provided for @uploadedBy.
  ///
  /// In es, this message translates to:
  /// **'Subido por'**
  String get uploadedBy;

  /// No description provided for @storagePolicy.
  ///
  /// In es, this message translates to:
  /// **'Política de almacenamiento'**
  String get storagePolicy;

  /// No description provided for @versionHistory.
  ///
  /// In es, this message translates to:
  /// **'Historial de versiones'**
  String get versionHistory;

  /// No description provided for @versionCurrent.
  ///
  /// In es, this message translates to:
  /// **'Versión actual'**
  String get versionCurrent;

  /// No description provided for @versionActions.
  ///
  /// In es, this message translates to:
  /// **'Acciones de la versión'**
  String get versionActions;

  /// No description provided for @restoreVersion.
  ///
  /// In es, this message translates to:
  /// **'Restaurar como actual'**
  String get restoreVersion;

  /// No description provided for @restoreVersionConfirm.
  ///
  /// In es, this message translates to:
  /// **'La versión del {time} pasará a ser el contenido actual de este archivo.'**
  String restoreVersionConfirm(Object time);

  /// No description provided for @versionRestored.
  ///
  /// In es, this message translates to:
  /// **'Versión restaurada'**
  String get versionRestored;

  /// No description provided for @deleteVersion.
  ///
  /// In es, this message translates to:
  /// **'Eliminar versión'**
  String get deleteVersion;

  /// No description provided for @deleteVersionConfirm.
  ///
  /// In es, this message translates to:
  /// **'La versión del {time} se eliminará permanentemente. No se puede deshacer.'**
  String deleteVersionConfirm(Object time);

  /// No description provided for @versionDeleted.
  ///
  /// In es, this message translates to:
  /// **'Versión eliminada'**
  String get versionDeleted;

  /// No description provided for @tags.
  ///
  /// In es, this message translates to:
  /// **'Etiquetas'**
  String get tags;

  /// No description provided for @addTag.
  ///
  /// In es, this message translates to:
  /// **'Añadir etiqueta'**
  String get addTag;

  /// No description provided for @tagName.
  ///
  /// In es, this message translates to:
  /// **'Nombre de la etiqueta'**
  String get tagName;

  /// No description provided for @removeTag.
  ///
  /// In es, this message translates to:
  /// **'Quitar la etiqueta {name}'**
  String removeTag(Object name);

  /// No description provided for @copyDirectLink.
  ///
  /// In es, this message translates to:
  /// **'Copiar enlace directo'**
  String get copyDirectLink;

  /// No description provided for @directLinkConfirm.
  ///
  /// In es, this message translates to:
  /// **'Al crear un enlace directo, este archivo queda accesible públicamente: cualquiera que tenga el enlace podrá descargarlo sin iniciar sesión.'**
  String get directLinkConfirm;

  /// No description provided for @directLinkNotAllowed.
  ///
  /// In es, this message translates to:
  /// **'Tu grupo de usuarios no puede crear enlaces directos'**
  String get directLinkNotAllowed;

  /// No description provided for @requestFailedCode.
  ///
  /// In es, this message translates to:
  /// **'La solicitud falló (código: {code})'**
  String requestFailedCode(Object code);

  /// No description provided for @sessionExpiredToast.
  ///
  /// In es, this message translates to:
  /// **'La sesión caducó; vuelve a iniciar sesión'**
  String get sessionExpiredToast;

  /// No description provided for @systemError.
  ///
  /// In es, this message translates to:
  /// **'Error del sistema'**
  String get systemError;

  /// No description provided for @musicPlayback.
  ///
  /// In es, this message translates to:
  /// **'Reproducción de música'**
  String get musicPlayback;

  /// No description provided for @appName.
  ///
  /// In es, this message translates to:
  /// **'CloudPavilion'**
  String get appName;

  /// No description provided for @remoteDownloadTask.
  ///
  /// In es, this message translates to:
  /// **'Tarea de descarga remota'**
  String get remoteDownloadTask;

  /// No description provided for @statusQueued.
  ///
  /// In es, this message translates to:
  /// **'En cola'**
  String get statusQueued;

  /// No description provided for @statusDownloading.
  ///
  /// In es, this message translates to:
  /// **'Descargando'**
  String get statusDownloading;

  /// No description provided for @statusTransferring.
  ///
  /// In es, this message translates to:
  /// **'Transfiriendo'**
  String get statusTransferring;

  /// No description provided for @statusSeeding.
  ///
  /// In es, this message translates to:
  /// **'Compartiendo (seeding)'**
  String get statusSeeding;

  /// No description provided for @statusProcessing.
  ///
  /// In es, this message translates to:
  /// **'Procesando'**
  String get statusProcessing;

  /// No description provided for @statusCompleted.
  ///
  /// In es, this message translates to:
  /// **'Completado'**
  String get statusCompleted;

  /// No description provided for @statusFailed.
  ///
  /// In es, this message translates to:
  /// **'Error'**
  String get statusFailed;

  /// No description provided for @statusCancelled.
  ///
  /// In es, this message translates to:
  /// **'Cancelado'**
  String get statusCancelled;

  /// No description provided for @statusUnknown.
  ///
  /// In es, this message translates to:
  /// **'Estado desconocido'**
  String get statusUnknown;

  /// No description provided for @unknownError.
  ///
  /// In es, this message translates to:
  /// **'Error desconocido'**
  String get unknownError;

  /// No description provided for @download.
  ///
  /// In es, this message translates to:
  /// **'Descargar'**
  String get download;

  /// No description provided for @share.
  ///
  /// In es, this message translates to:
  /// **'Compartir'**
  String get share;

  /// No description provided for @delete.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get delete;

  /// No description provided for @more.
  ///
  /// In es, this message translates to:
  /// **'Más'**
  String get more;

  /// No description provided for @moreActions.
  ///
  /// In es, this message translates to:
  /// **'Más acciones'**
  String get moreActions;

  /// No description provided for @rename.
  ///
  /// In es, this message translates to:
  /// **'Renombrar'**
  String get rename;

  /// No description provided for @moveOrCopy.
  ///
  /// In es, this message translates to:
  /// **'Mover / Copiar'**
  String get moveOrCopy;

  /// No description provided for @details.
  ///
  /// In es, this message translates to:
  /// **'Detalles'**
  String get details;

  /// No description provided for @detailsSingleOnly.
  ///
  /// In es, this message translates to:
  /// **'Selecciona un solo archivo para ver sus detalles'**
  String get detailsSingleOnly;

  /// No description provided for @folderDownloadUnsupported.
  ///
  /// In es, this message translates to:
  /// **'Todavía no se pueden descargar carpetas'**
  String get folderDownloadUnsupported;

  /// No description provided for @downloadsAddedPartial.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 descarga añadida} other{{count} descargas añadidas}}, {failed} con error ({error})'**
  String downloadsAddedPartial(int count, int failed, Object error);

  /// No description provided for @downloadsAdded.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 descarga añadida} other{{count} descargas añadidas}}'**
  String downloadsAdded(int count);

  /// No description provided for @deleteSelected.
  ///
  /// In es, this message translates to:
  /// **'Eliminar selección'**
  String get deleteSelected;

  /// No description provided for @trashItemsConfirm.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{¿Mover el elemento seleccionado a la papelera?} other{¿Mover los {count} elementos seleccionados a la papelera?}}'**
  String trashItemsConfirm(int count);

  /// No description provided for @fileInUse.
  ///
  /// In es, this message translates to:
  /// **'Archivo en uso'**
  String get fileInUse;

  /// No description provided for @fileInUseMessage.
  ///
  /// In es, this message translates to:
  /// **'Algunos archivos están en uso y no se pueden eliminar. Si eres el propietario, puedes forzar el desbloqueo y reintentar.'**
  String get fileInUseMessage;

  /// No description provided for @deleteFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo eliminar: {error}'**
  String deleteFailed(Object error);

  /// No description provided for @fileCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 archivo} other{{count} archivos}}'**
  String fileCount(int count);

  /// No description provided for @sharesCreatedPartial.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 enlace creado} other{{count} enlaces creados}}, {failed} con error ({error}). Copiado al portapapeles'**
  String sharesCreatedPartial(int count, int failed, Object error);

  /// No description provided for @sharesCreated.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Enlace creado y copiado} other{{count} enlaces creados y copiados}}'**
  String sharesCreated(int count);

  /// No description provided for @createShareFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo compartir: {error}'**
  String createShareFailed(Object error);

  /// No description provided for @copy.
  ///
  /// In es, this message translates to:
  /// **'Copiar'**
  String get copy;

  /// No description provided for @move.
  ///
  /// In es, this message translates to:
  /// **'Mover'**
  String get move;

  /// No description provided for @renameSingleOnly.
  ///
  /// In es, this message translates to:
  /// **'Selecciona un solo archivo para renombrarlo'**
  String get renameSingleOnly;

  /// No description provided for @newName.
  ///
  /// In es, this message translates to:
  /// **'Nombre nuevo'**
  String get newName;

  /// No description provided for @renameFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo renombrar: {error}'**
  String renameFailed(Object error);

  /// No description provided for @moveIntoSelfError.
  ///
  /// In es, this message translates to:
  /// **'No puedes mover un elemento dentro de sí mismo ni de sus subcarpetas'**
  String get moveIntoSelfError;

  /// No description provided for @sameFolderError.
  ///
  /// In es, this message translates to:
  /// **'La carpeta de destino es la misma que la de origen'**
  String get sameFolderError;

  /// No description provided for @passwordTooShort.
  ///
  /// In es, this message translates to:
  /// **'La contraseña debe tener al menos 6 caracteres'**
  String get passwordTooShort;

  /// No description provided for @passwordMismatch.
  ///
  /// In es, this message translates to:
  /// **'Las contraseñas no coinciden'**
  String get passwordMismatch;

  /// No description provided for @passwordChanged.
  ///
  /// In es, this message translates to:
  /// **'Contraseña cambiada; vuelve a iniciar sesión'**
  String get passwordChanged;

  /// No description provided for @passwordChangeFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cambiar la contraseña: {error}'**
  String passwordChangeFailed(Object error);

  /// No description provided for @privacySecurity.
  ///
  /// In es, this message translates to:
  /// **'Privacidad y seguridad'**
  String get privacySecurity;

  /// No description provided for @passwordSection.
  ///
  /// In es, this message translates to:
  /// **'Contraseña'**
  String get passwordSection;

  /// No description provided for @currentPassword.
  ///
  /// In es, this message translates to:
  /// **'Contraseña actual'**
  String get currentPassword;

  /// No description provided for @newPasswordHint.
  ///
  /// In es, this message translates to:
  /// **'Contraseña nueva (mínimo 6 caracteres)'**
  String get newPasswordHint;

  /// No description provided for @confirmNewPassword.
  ///
  /// In es, this message translates to:
  /// **'Confirma la contraseña nueva'**
  String get confirmNewPassword;

  /// No description provided for @saving.
  ///
  /// In es, this message translates to:
  /// **'Guardando…'**
  String get saving;

  /// No description provided for @saveNewPassword.
  ///
  /// In es, this message translates to:
  /// **'Guardar contraseña'**
  String get saveNewPassword;

  /// No description provided for @fingerprintProtection.
  ///
  /// In es, this message translates to:
  /// **'Protección con huella'**
  String get fingerprintProtection;

  /// No description provided for @fingerprintForSwitch.
  ///
  /// In es, this message translates to:
  /// **'Pedir huella al cambiar de cuenta'**
  String get fingerprintForSwitch;

  /// No description provided for @fingerprintDescription.
  ///
  /// In es, this message translates to:
  /// **'Si lo activas, tendrás que verificar tu huella para cambiar de cuenta en «Administrar cuentas». Así nadie más podrá entrar en las cuentas guardadas en este dispositivo'**
  String get fingerprintDescription;

  /// No description provided for @noCacheToClear.
  ///
  /// In es, this message translates to:
  /// **'No hay caché que borrar'**
  String get noCacheToClear;

  /// No description provided for @clearCache.
  ///
  /// In es, this message translates to:
  /// **'Borrar caché'**
  String get clearCache;

  /// No description provided for @clearCacheConfirm.
  ///
  /// In es, this message translates to:
  /// **'Se borrarán {size} de caché (miniaturas, música guardada, etc.). Se volverá a cargar cuando haga falta. ¿Continuar?'**
  String clearCacheConfirm(Object size);

  /// No description provided for @clear.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get clear;

  /// No description provided for @cacheCleared.
  ///
  /// In es, this message translates to:
  /// **'Caché borrada: {size}'**
  String cacheCleared(Object size);

  /// No description provided for @myAccount.
  ///
  /// In es, this message translates to:
  /// **'Mi cuenta'**
  String get myAccount;

  /// No description provided for @supportQrMessage.
  ///
  /// In es, this message translates to:
  /// **'Si te gusta la app, puedes apoyarla escaneando el código'**
  String get supportQrMessage;

  /// No description provided for @thanksForSupport.
  ///
  /// In es, this message translates to:
  /// **'Gracias por tu apoyo'**
  String get thanksForSupport;

  /// No description provided for @noNickname.
  ///
  /// In es, this message translates to:
  /// **'Sin apodo'**
  String get noNickname;

  /// No description provided for @appearance.
  ///
  /// In es, this message translates to:
  /// **'Apariencia'**
  String get appearance;

  /// No description provided for @myShares.
  ///
  /// In es, this message translates to:
  /// **'Mis enlaces'**
  String get myShares;

  /// No description provided for @moreSettings.
  ///
  /// In es, this message translates to:
  /// **'Más ajustes'**
  String get moreSettings;

  /// No description provided for @projectPage.
  ///
  /// In es, this message translates to:
  /// **'Página del proyecto'**
  String get projectPage;

  /// No description provided for @downloadPath.
  ///
  /// In es, this message translates to:
  /// **'Carpeta de descargas'**
  String get downloadPath;

  /// No description provided for @checkUpdates.
  ///
  /// In es, this message translates to:
  /// **'Buscar actualizaciones'**
  String get checkUpdates;

  /// No description provided for @supportDeveloper.
  ///
  /// In es, this message translates to:
  /// **'Apoyar al desarrollador'**
  String get supportDeveloper;

  /// No description provided for @appearanceDescription.
  ///
  /// In es, this message translates to:
  /// **'Elige el modo de visualización'**
  String get appearanceDescription;

  /// No description provided for @themeLight.
  ///
  /// In es, this message translates to:
  /// **'Claro'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In es, this message translates to:
  /// **'Oscuro'**
  String get themeDark;

  /// No description provided for @followSystem.
  ///
  /// In es, this message translates to:
  /// **'Según el sistema'**
  String get followSystem;

  /// No description provided for @downloadPathDescription.
  ///
  /// In es, this message translates to:
  /// **'Elige dónde guardar los archivos descargados'**
  String get downloadPathDescription;

  /// No description provided for @systemDownloadFolder.
  ///
  /// In es, this message translates to:
  /// **'Descargas del sistema'**
  String get systemDownloadFolder;

  /// No description provided for @systemDownloadFolderDescription.
  ///
  /// In es, this message translates to:
  /// **'Guarda los archivos en la carpeta Download del sistema'**
  String get systemDownloadFolderDescription;

  /// No description provided for @appFolder.
  ///
  /// In es, this message translates to:
  /// **'Carpeta de la app'**
  String get appFolder;

  /// No description provided for @appFolderDescription.
  ///
  /// In es, this message translates to:
  /// **'Crea la carpeta cloudreve en la raíz del teléfono para guardar las descargas'**
  String get appFolderDescription;

  /// No description provided for @permissionRequired.
  ///
  /// In es, this message translates to:
  /// **'Permiso necesario'**
  String get permissionRequired;

  /// No description provided for @allFilesPermissionMessage.
  ///
  /// In es, this message translates to:
  /// **'Para guardar en /storage/emulated/0/cloudreve hay que activar el permiso «Acceso a todos los archivos». ¿Ir a los ajustes?'**
  String get allFilesPermissionMessage;

  /// No description provided for @grantPermission.
  ///
  /// In es, this message translates to:
  /// **'Dar permiso'**
  String get grantPermission;

  /// No description provided for @logOut.
  ///
  /// In es, this message translates to:
  /// **'Cerrar sesión'**
  String get logOut;

  /// No description provided for @logOutConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Seguro que quieres cerrar sesión?\nSe detendrán todas las tareas en curso, como subidas y descargas\nLos archivos sin conexión se borrarán de este dispositivo'**
  String get logOutConfirm;

  /// No description provided for @avatarFallback.
  ///
  /// In es, this message translates to:
  /// **'C'**
  String get avatarFallback;

  /// No description provided for @tabFiles.
  ///
  /// In es, this message translates to:
  /// **'Archivos'**
  String get tabFiles;

  /// No description provided for @tabCategories.
  ///
  /// In es, this message translates to:
  /// **'Categorías'**
  String get tabCategories;

  /// No description provided for @tabTransfers.
  ///
  /// In es, this message translates to:
  /// **'Transferencias'**
  String get tabTransfers;

  /// No description provided for @tabAccount.
  ///
  /// In es, this message translates to:
  /// **'Cuenta'**
  String get tabAccount;

  /// No description provided for @images.
  ///
  /// In es, this message translates to:
  /// **'Imágenes'**
  String get images;

  /// No description provided for @videos.
  ///
  /// In es, this message translates to:
  /// **'Vídeos'**
  String get videos;

  /// No description provided for @music.
  ///
  /// In es, this message translates to:
  /// **'Música'**
  String get music;

  /// No description provided for @documents.
  ///
  /// In es, this message translates to:
  /// **'Docs'**
  String get documents;

  /// No description provided for @categoriesSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Filtra rápido por tipo de archivo'**
  String get categoriesSubtitle;

  /// No description provided for @pullToRetry.
  ///
  /// In es, this message translates to:
  /// **'desliza hacia abajo para reintentar'**
  String get pullToRetry;

  /// No description provided for @loadFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar: {error}'**
  String loadFailed(Object error);

  /// No description provided for @loadMoreFailedRetry.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron cargar más; reintenta'**
  String get loadMoreFailedRetry;

  /// No description provided for @selectedCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 seleccionado} other{{count} seleccionados}}'**
  String selectedCount(int count);

  /// No description provided for @selectAll.
  ///
  /// In es, this message translates to:
  /// **'Todo'**
  String get selectAll;

  /// No description provided for @noFiles.
  ///
  /// In es, this message translates to:
  /// **'No hay archivos'**
  String get noFiles;

  /// No description provided for @noFilesInCategory.
  ///
  /// In es, this message translates to:
  /// **'Todavía no hay archivos en esta categoría'**
  String get noFilesInCategory;

  /// No description provided for @allFiles.
  ///
  /// In es, this message translates to:
  /// **'Todos los archivos'**
  String get allFiles;

  /// No description provided for @sortDefault.
  ///
  /// In es, this message translates to:
  /// **'Predeterminado'**
  String get sortDefault;

  /// No description provided for @sortByName.
  ///
  /// In es, this message translates to:
  /// **'Por nombre'**
  String get sortByName;

  /// No description provided for @sortBySize.
  ///
  /// In es, this message translates to:
  /// **'Por tamaño'**
  String get sortBySize;

  /// No description provided for @sortByModified.
  ///
  /// In es, this message translates to:
  /// **'Por fecha de modificación'**
  String get sortByModified;

  /// No description provided for @parallelUploads.
  ///
  /// In es, this message translates to:
  /// **'Subidas simultáneas'**
  String get parallelUploads;

  /// No description provided for @parallelUploadsDescription.
  ///
  /// In es, this message translates to:
  /// **'Tareas de subida a la vez (1~20); un valor mayor acelera la cola'**
  String get parallelUploadsDescription;

  /// No description provided for @parallelUploadsValue.
  ///
  /// In es, this message translates to:
  /// **'{count}'**
  String parallelUploadsValue(int count);

  /// No description provided for @save.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get save;

  /// No description provided for @transfersSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Tus descargas y subidas'**
  String get transfersSubtitle;

  /// No description provided for @noDownloads.
  ///
  /// In es, this message translates to:
  /// **'No hay descargas'**
  String get noDownloads;

  /// No description provided for @noDownloadsHint.
  ///
  /// In es, this message translates to:
  /// **'Elige archivos en «Archivos» para empezar a descargar'**
  String get noDownloadsHint;

  /// No description provided for @noUploads.
  ///
  /// In es, this message translates to:
  /// **'No hay subidas'**
  String get noUploads;

  /// No description provided for @noUploadsHint.
  ///
  /// In es, this message translates to:
  /// **'Toca subir en «Archivos» para empezar'**
  String get noUploadsHint;

  /// No description provided for @downloadFailed.
  ///
  /// In es, this message translates to:
  /// **'Error al descargar: {error}'**
  String downloadFailed(Object error);

  /// No description provided for @pause.
  ///
  /// In es, this message translates to:
  /// **'Pausar'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In es, this message translates to:
  /// **'Reanudar'**
  String get resume;

  /// No description provided for @nameConflictMessage.
  ///
  /// In es, this message translates to:
  /// **'«{name}» ya existe. Al reemplazar se sube una versión nueva; la anterior se conserva si el historial de versiones está activado.'**
  String nameConflictMessage(String name);

  /// No description provided for @nameConflictFolderMessage.
  ///
  /// In es, this message translates to:
  /// **'«{name}» ya existe como carpeta o acceso directo, así que no se puede reemplazar.'**
  String nameConflictFolderMessage(String name);

  /// No description provided for @replaceFile.
  ///
  /// In es, this message translates to:
  /// **'Reemplazar'**
  String get replaceFile;

  /// No description provided for @keepBoth.
  ///
  /// In es, this message translates to:
  /// **'Conservar ambos'**
  String get keepBoth;

  /// No description provided for @skipFile.
  ///
  /// In es, this message translates to:
  /// **'Omitir'**
  String get skipFile;

  /// No description provided for @applyToAll.
  ///
  /// In es, this message translates to:
  /// **'Aplicar a los {count} conflictos'**
  String applyToAll(int count);

  /// No description provided for @uploadNameConflict.
  ///
  /// In es, this message translates to:
  /// **'El nombre está ocupado o el archivo cambió en el servidor. Reanuda para elegir qué hacer'**
  String get uploadNameConflict;

  /// No description provided for @uploadCompleted.
  ///
  /// In es, this message translates to:
  /// **'Subida completada'**
  String get uploadCompleted;

  /// No description provided for @uploadFailed.
  ///
  /// In es, this message translates to:
  /// **'Error al subir: {error}'**
  String uploadFailed(Object error);

  /// No description provided for @pausedRestart.
  ///
  /// In es, this message translates to:
  /// **'En pausa: al reanudar empieza de nuevo'**
  String get pausedRestart;

  /// No description provided for @pausedProgress.
  ///
  /// In es, this message translates to:
  /// **'En pausa: {done} / {total}'**
  String pausedProgress(Object done, Object total);

  /// No description provided for @pausedAmount.
  ///
  /// In es, this message translates to:
  /// **'En pausa: {done}'**
  String pausedAmount(Object done);

  /// No description provided for @paused.
  ///
  /// In es, this message translates to:
  /// **'En pausa'**
  String get paused;

  /// No description provided for @clearHistory.
  ///
  /// In es, this message translates to:
  /// **'Vaciar historial'**
  String get clearHistory;

  /// No description provided for @clearHistoryConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar todos los registros terminados, incluidos los fallidos y cancelados? Las tareas en curso no se borrarán.'**
  String get clearHistoryConfirm;

  /// No description provided for @emptyAction.
  ///
  /// In es, this message translates to:
  /// **'Vaciar'**
  String get emptyAction;

  /// No description provided for @emptyFolder.
  ///
  /// In es, this message translates to:
  /// **'Aquí no hay nada'**
  String get emptyFolder;

  /// No description provided for @emptyFolderHint.
  ///
  /// In es, this message translates to:
  /// **'Sube tu primer archivo para empezar'**
  String get emptyFolderHint;

  /// No description provided for @uploadFiles.
  ///
  /// In es, this message translates to:
  /// **'Subir archivos'**
  String get uploadFiles;

  /// No description provided for @uploadFolder.
  ///
  /// In es, this message translates to:
  /// **'Subir carpeta'**
  String get uploadFolder;

  /// No description provided for @unreadableSkipped.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 elemento no se pudo leer y se omitió} other{{count} elementos no se pudieron leer y se omitieron}}'**
  String unreadableSkipped(int count);

  /// No description provided for @quickActions.
  ///
  /// In es, this message translates to:
  /// **'Acciones rápidas'**
  String get quickActions;

  /// No description provided for @newFolder.
  ///
  /// In es, this message translates to:
  /// **'Nueva carpeta'**
  String get newFolder;

  /// No description provided for @newFile.
  ///
  /// In es, this message translates to:
  /// **'Nuevo archivo'**
  String get newFile;

  /// No description provided for @remoteDownload.
  ///
  /// In es, this message translates to:
  /// **'Descarga remota'**
  String get remoteDownload;

  /// No description provided for @myFiles.
  ///
  /// In es, this message translates to:
  /// **'Mis archivos'**
  String get myFiles;

  /// No description provided for @pleaseRetry.
  ///
  /// In es, this message translates to:
  /// **'reintenta'**
  String get pleaseRetry;

  /// No description provided for @loadMoreFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron cargar más: {error}'**
  String loadMoreFailed(Object error);

  /// No description provided for @folderWithTime.
  ///
  /// In es, this message translates to:
  /// **'Carpeta · {time}'**
  String folderWithTime(Object time);

  /// No description provided for @compressToZip.
  ///
  /// In es, this message translates to:
  /// **'Comprimir en ZIP'**
  String get compressToZip;

  /// No description provided for @extract.
  ///
  /// In es, this message translates to:
  /// **'Extraer'**
  String get extract;

  /// No description provided for @extractConfirm.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{¿Extraer el archivo comprimido seleccionado en la carpeta elegida?} other{¿Extraer los {count} archivos comprimidos seleccionados en la carpeta elegida?}}'**
  String extractConfirm(int count);

  /// No description provided for @extractTo.
  ///
  /// In es, this message translates to:
  /// **'Extraer en'**
  String get extractTo;

  /// No description provided for @extractHere.
  ///
  /// In es, this message translates to:
  /// **'Extraer aquí'**
  String get extractHere;

  /// No description provided for @extractTask.
  ///
  /// In es, this message translates to:
  /// **'Extraer {name}'**
  String extractTask(Object name);

  /// No description provided for @extractStarted.
  ///
  /// In es, this message translates to:
  /// **'Extracción iniciada en segundo plano; te avisaremos al terminar'**
  String get extractStarted;

  /// No description provided for @downloadAsZip.
  ///
  /// In es, this message translates to:
  /// **'Descargar como ZIP'**
  String get downloadAsZip;

  /// No description provided for @downloadAsZipConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Comprimir «{name}» en ZIP y descargarlo automáticamente?'**
  String downloadAsZipConfirm(Object name);

  /// No description provided for @zipDownloadStarted.
  ///
  /// In es, this message translates to:
  /// **'Compresión iniciada; la descarga empezará al terminar'**
  String get zipDownloadStarted;

  /// No description provided for @zipFailedRetry.
  ///
  /// In es, this message translates to:
  /// **'No se pudo comprimir; inténtalo más tarde'**
  String get zipFailedRetry;

  /// No description provided for @downloadStartedZip.
  ///
  /// In es, this message translates to:
  /// **'Descargando {name}.zip'**
  String downloadStartedZip(Object name);

  /// No description provided for @zipDownloadFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo descargar el ZIP: {error}'**
  String zipDownloadFailed(Object error);

  /// No description provided for @archiveIncomplete.
  ///
  /// In es, this message translates to:
  /// **'El servidor no entregó un ZIP completo'**
  String get archiveIncomplete;

  /// No description provided for @compressTo.
  ///
  /// In es, this message translates to:
  /// **'Comprimir en'**
  String get compressTo;

  /// No description provided for @compressHere.
  ///
  /// In es, this message translates to:
  /// **'Comprimir aquí'**
  String get compressHere;

  /// No description provided for @zipName.
  ///
  /// In es, this message translates to:
  /// **'Nombre del ZIP'**
  String get zipName;

  /// No description provided for @compressTask.
  ///
  /// In es, this message translates to:
  /// **'Comprimir {name}'**
  String compressTask(Object name);

  /// No description provided for @compressFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo iniciar la compresión: {error}'**
  String compressFailed(Object error);

  /// No description provided for @compressStarted.
  ///
  /// In es, this message translates to:
  /// **'Compresión iniciada en segundo plano; te avisaremos al terminar'**
  String get compressStarted;

  /// No description provided for @folderName.
  ///
  /// In es, this message translates to:
  /// **'Nombre de la carpeta'**
  String get folderName;

  /// No description provided for @createFolderFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo crear la carpeta: {error}'**
  String createFolderFailed(Object error);

  /// No description provided for @uploadsAdded.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 subida añadida} other{{count} subidas añadidas}}. Mira el progreso en «Transferencias»'**
  String uploadsAdded(int count);

  /// No description provided for @fileNameHint.
  ///
  /// In es, this message translates to:
  /// **'Nombre del archivo (p. ej. notas.txt)'**
  String get fileNameHint;

  /// No description provided for @defaultFileName.
  ///
  /// In es, this message translates to:
  /// **'Nuevo archivo.txt'**
  String get defaultFileName;

  /// No description provided for @createFileFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo crear el archivo: {error}'**
  String createFileFailed(Object error);

  /// No description provided for @itemCreated.
  ///
  /// In es, this message translates to:
  /// **'«{name}» creado'**
  String itemCreated(Object name);

  /// No description provided for @searchFiles.
  ///
  /// In es, this message translates to:
  /// **'Buscar archivos'**
  String get searchFiles;

  /// No description provided for @searchPrompt.
  ///
  /// In es, this message translates to:
  /// **'Escribe para buscar archivos'**
  String get searchPrompt;

  /// No description provided for @searchPromptHint.
  ///
  /// In es, this message translates to:
  /// **'Busca en todos los archivos de este servidor'**
  String get searchPromptHint;

  /// No description provided for @recentSearches.
  ///
  /// In es, this message translates to:
  /// **'Búsquedas recientes'**
  String get recentSearches;

  /// No description provided for @noSearchResults.
  ///
  /// In es, this message translates to:
  /// **'No se encontraron archivos'**
  String get noSearchResults;

  /// No description provided for @noSearchResultsHint.
  ///
  /// In es, this message translates to:
  /// **'Prueba con otra palabra'**
  String get noSearchResultsHint;

  /// No description provided for @linkCopied.
  ///
  /// In es, this message translates to:
  /// **'Enlace copiado: {url}'**
  String linkCopied(Object url);

  /// No description provided for @deleteShare.
  ///
  /// In es, this message translates to:
  /// **'Eliminar enlace'**
  String get deleteShare;

  /// No description provided for @deleteShareConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Eliminar el enlace compartido de «{name}»?'**
  String deleteShareConfirm(Object name);

  /// No description provided for @shareDeleted.
  ///
  /// In es, this message translates to:
  /// **'Enlace eliminado'**
  String get shareDeleted;

  /// No description provided for @shareExpired.
  ///
  /// In es, this message translates to:
  /// **'Caducado'**
  String get shareExpired;

  /// No description provided for @shareNoExpiry.
  ///
  /// In es, this message translates to:
  /// **'Sin caducidad'**
  String get shareNoExpiry;

  /// No description provided for @shareExpiresOn.
  ///
  /// In es, this message translates to:
  /// **'Hasta {day}/{month}/{year}'**
  String shareExpiresOn(Object year, Object month, Object day);

  /// No description provided for @downloadsRemaining.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Queda 1 descarga} other{Quedan {count} descargas}}'**
  String downloadsRemaining(int count);

  /// No description provided for @downloadsMade.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 descarga} other{{count} descargas}}'**
  String downloadsMade(int count);

  /// No description provided for @editShare.
  ///
  /// In es, this message translates to:
  /// **'Editar enlace'**
  String get editShare;

  /// No description provided for @accessPasswordReadOnly.
  ///
  /// In es, this message translates to:
  /// **'La contraseña de acceso no se puede cambiar'**
  String get accessPasswordReadOnly;

  /// No description provided for @expiry.
  ///
  /// In es, this message translates to:
  /// **'Caducidad'**
  String get expiry;

  /// No description provided for @expiryNever.
  ///
  /// In es, this message translates to:
  /// **'Nunca'**
  String get expiryNever;

  /// No description provided for @expiryOneDay.
  ///
  /// In es, this message translates to:
  /// **'1 día'**
  String get expiryOneDay;

  /// No description provided for @expirySevenDays.
  ///
  /// In es, this message translates to:
  /// **'7 días'**
  String get expirySevenDays;

  /// No description provided for @expiryThirtyDays.
  ///
  /// In es, this message translates to:
  /// **'30 días'**
  String get expiryThirtyDays;

  /// No description provided for @expireAfterDownloads.
  ///
  /// In es, this message translates to:
  /// **'Caducar tras las descargas'**
  String get expireAfterDownloads;

  /// No description provided for @downloadLimit.
  ///
  /// In es, this message translates to:
  /// **'Descargas permitidas'**
  String get downloadLimit;

  /// No description provided for @downloadLimitHint.
  ///
  /// In es, this message translates to:
  /// **'Caduca al alcanzar el límite'**
  String get downloadLimitHint;

  /// No description provided for @loadShareFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron obtener los datos del enlace: {error}'**
  String loadShareFailed(Object error);

  /// No description provided for @shareUnavailable.
  ///
  /// In es, this message translates to:
  /// **'El enlace caducó o el archivo ya no está disponible; elimínalo y crea otro'**
  String get shareUnavailable;

  /// No description provided for @shareSourceMissing.
  ///
  /// In es, this message translates to:
  /// **'No se pudo editar: no se encontró el archivo de origen'**
  String get shareSourceMissing;

  /// No description provided for @shareUpdated.
  ///
  /// In es, this message translates to:
  /// **'Enlace actualizado'**
  String get shareUpdated;

  /// No description provided for @editFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo editar: {error}'**
  String editFailed(Object error);

  /// No description provided for @allShares.
  ///
  /// In es, this message translates to:
  /// **'Todos los enlaces'**
  String get allShares;

  /// No description provided for @sortByTime.
  ///
  /// In es, this message translates to:
  /// **'Por fecha'**
  String get sortByTime;

  /// No description provided for @sortByViews.
  ///
  /// In es, this message translates to:
  /// **'Por visitas'**
  String get sortByViews;

  /// No description provided for @sortByExpired.
  ///
  /// In es, this message translates to:
  /// **'Por caducidad'**
  String get sortByExpired;

  /// No description provided for @noShares.
  ///
  /// In es, this message translates to:
  /// **'No hay enlaces compartidos'**
  String get noShares;

  /// No description provided for @noSharesHint.
  ///
  /// In es, this message translates to:
  /// **'Mantén pulsado un archivo en «Archivos» para compartirlo'**
  String get noSharesHint;

  /// No description provided for @visitCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 visita} other{{count} visitas}}'**
  String visitCount(int count);

  /// No description provided for @copyLink.
  ///
  /// In es, this message translates to:
  /// **'Copiar enlace'**
  String get copyLink;

  /// No description provided for @restoreFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo restaurar: {error}'**
  String restoreFailed(Object error);

  /// No description provided for @itemRestored.
  ///
  /// In es, this message translates to:
  /// **'«{name}» restaurado'**
  String itemRestored(Object name);

  /// No description provided for @deleteForever.
  ///
  /// In es, this message translates to:
  /// **'Eliminar para siempre'**
  String get deleteForever;

  /// No description provided for @deleteForeverConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Eliminar «{name}» para siempre? Esta acción no se puede deshacer'**
  String deleteForeverConfirm(Object name);

  /// No description provided for @itemDeletedForever.
  ///
  /// In es, this message translates to:
  /// **'«{name}» eliminado para siempre'**
  String itemDeletedForever(Object name);

  /// No description provided for @emptyTrash.
  ///
  /// In es, this message translates to:
  /// **'Vaciar papelera'**
  String get emptyTrash;

  /// No description provided for @emptyTrashConfirm.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{¿Eliminar para siempre el único elemento de la papelera?} other{¿Eliminar para siempre los {count} elementos de la papelera?}} Esta acción no se puede deshacer'**
  String emptyTrashConfirm(int count);

  /// No description provided for @trashEmptied.
  ///
  /// In es, this message translates to:
  /// **'Papelera vaciada'**
  String get trashEmptied;

  /// No description provided for @trash.
  ///
  /// In es, this message translates to:
  /// **'Papelera'**
  String get trash;

  /// No description provided for @sortByDeleted.
  ///
  /// In es, this message translates to:
  /// **'Por fecha de eliminación'**
  String get sortByDeleted;

  /// No description provided for @trashIsEmpty.
  ///
  /// In es, this message translates to:
  /// **'La papelera está vacía'**
  String get trashIsEmpty;

  /// No description provided for @trashIsEmptyHint.
  ///
  /// In es, this message translates to:
  /// **'Los archivos eliminados llegan aquí y se borran a los 30 días'**
  String get trashIsEmptyHint;

  /// No description provided for @offlineTitle.
  ///
  /// In es, this message translates to:
  /// **'Disponibles sin conexión'**
  String get offlineTitle;

  /// No description provided for @offlineKeep.
  ///
  /// In es, this message translates to:
  /// **'Disponible sin conexión'**
  String get offlineKeep;

  /// No description provided for @offlineRemove.
  ///
  /// In es, this message translates to:
  /// **'Quitar copia sin conexión'**
  String get offlineRemove;

  /// No description provided for @offlineDownloading.
  ///
  /// In es, this message translates to:
  /// **'Descargando para usar sin conexión…'**
  String get offlineDownloading;

  /// No description provided for @offlineReady.
  ///
  /// In es, this message translates to:
  /// **'Disponible sin conexión'**
  String get offlineReady;

  /// No description provided for @offlinePending.
  ///
  /// In es, this message translates to:
  /// **'Aún no se pudo descargar; se volverá a intentar'**
  String get offlinePending;

  /// No description provided for @offlineFoldersIgnored.
  ///
  /// In es, this message translates to:
  /// **'Las carpetas no se pueden guardar sin conexión, solo archivos'**
  String get offlineFoldersIgnored;

  /// No description provided for @offlineKeptEdits.
  ///
  /// In es, this message translates to:
  /// **'Tiene cambios sin subir: la copia local se conserva hasta que se suban'**
  String get offlineKeptEdits;

  /// No description provided for @offlineEmpty.
  ///
  /// In es, this message translates to:
  /// **'No hay archivos sin conexión'**
  String get offlineEmpty;

  /// No description provided for @offlineEmptyHint.
  ///
  /// In es, this message translates to:
  /// **'Elige «Disponible sin conexión» en un archivo para abrirlo sin internet'**
  String get offlineEmptyHint;

  /// No description provided for @offlineNotDownloaded.
  ///
  /// In es, this message translates to:
  /// **'Aún sin descargar'**
  String get offlineNotDownloaded;

  /// No description provided for @offlineGone.
  ///
  /// In es, this message translates to:
  /// **'Ya no está en la nube'**
  String get offlineGone;

  /// No description provided for @offlineCannotOpen.
  ///
  /// In es, this message translates to:
  /// **'Este tipo de archivo no se puede abrir sin conexión en este dispositivo'**
  String get offlineCannotOpen;

  /// No description provided for @logIn.
  ///
  /// In es, this message translates to:
  /// **'Iniciar sesión'**
  String get logIn;

  /// No description provided for @serverAddress.
  ///
  /// In es, this message translates to:
  /// **'Dirección del servidor'**
  String get serverAddress;

  /// No description provided for @email.
  ///
  /// In es, this message translates to:
  /// **'Correo'**
  String get email;

  /// No description provided for @emailHint.
  ///
  /// In es, this message translates to:
  /// **'Correo electrónico'**
  String get emailHint;

  /// No description provided for @password.
  ///
  /// In es, this message translates to:
  /// **'Contraseña'**
  String get password;

  /// No description provided for @passwordHint.
  ///
  /// In es, this message translates to:
  /// **'Tu contraseña'**
  String get passwordHint;

  /// No description provided for @showPassword.
  ///
  /// In es, this message translates to:
  /// **'Mostrar contraseña'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In es, this message translates to:
  /// **'Ocultar contraseña'**
  String get hidePassword;

  /// No description provided for @movedToTrash.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 elemento movido a la papelera} other{{count} elementos movidos a la papelera}}'**
  String movedToTrash(int count);

  /// No description provided for @view.
  ///
  /// In es, this message translates to:
  /// **'Ver'**
  String get view;

  /// No description provided for @restore.
  ///
  /// In es, this message translates to:
  /// **'Restaurar'**
  String get restore;

  /// No description provided for @itemsRestored.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 elemento restaurado} other{{count} elementos restaurados}}'**
  String itemsRestored(int count);

  /// No description provided for @itemsDeletedForever.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 elemento eliminado para siempre} other{{count} elementos eliminados para siempre}}'**
  String itemsDeletedForever(int count);

  /// No description provided for @deleteForeverManyConfirm.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{¿Eliminar 1 elemento para siempre?} other{¿Eliminar {count} elementos para siempre?}} Esta acción no se puede deshacer'**
  String deleteForeverManyConfirm(int count);

  /// No description provided for @manageAccounts.
  ///
  /// In es, this message translates to:
  /// **'Administrar cuentas'**
  String get manageAccounts;

  /// No description provided for @logInWithBrowser.
  ///
  /// In es, this message translates to:
  /// **'Entrar con passkey (navegador)'**
  String get logInWithBrowser;

  /// No description provided for @browserLoginDone.
  ///
  /// In es, this message translates to:
  /// **'Listo. Ya puedes volver a la app.'**
  String get browserLoginDone;

  /// No description provided for @emailRequired.
  ///
  /// In es, this message translates to:
  /// **'Escribe tu correo'**
  String get emailRequired;

  /// No description provided for @passwordRequired.
  ///
  /// In es, this message translates to:
  /// **'Escribe tu contraseña'**
  String get passwordRequired;

  /// No description provided for @forgotPassword.
  ///
  /// In es, this message translates to:
  /// **'¿Olvidaste tu contraseña?'**
  String get forgotPassword;

  /// No description provided for @createAccount.
  ///
  /// In es, this message translates to:
  /// **'Crear cuenta'**
  String get createAccount;

  /// No description provided for @registerDisabled.
  ///
  /// In es, this message translates to:
  /// **'Este sitio no permite registrarse'**
  String get registerDisabled;

  /// No description provided for @accountCreated.
  ///
  /// In es, this message translates to:
  /// **'Cuenta creada. Ya puedes iniciar sesión'**
  String get accountCreated;

  /// No description provided for @activationEmailSent.
  ///
  /// In es, this message translates to:
  /// **'Te enviamos un correo para activar tu cuenta'**
  String get activationEmailSent;

  /// No description provided for @emailInUse.
  ///
  /// In es, this message translates to:
  /// **'Ese correo ya está registrado'**
  String get emailInUse;

  /// No description provided for @resetEmailSent.
  ///
  /// In es, this message translates to:
  /// **'Te enviamos un correo para restablecer la contraseña'**
  String get resetEmailSent;

  /// No description provided for @passwordConfirm.
  ///
  /// In es, this message translates to:
  /// **'Confirmar contraseña'**
  String get passwordConfirm;

  /// No description provided for @searchContent.
  ///
  /// In es, this message translates to:
  /// **'Buscar en el contenido'**
  String get searchContent;

  /// No description provided for @openInOffice.
  ///
  /// In es, this message translates to:
  /// **'Abrir con Office'**
  String get openInOffice;

  /// No description provided for @officeUnavailable.
  ///
  /// In es, this message translates to:
  /// **'El editor online del sitio no está disponible para este archivo'**
  String get officeUnavailable;

  /// No description provided for @captchaHint.
  ///
  /// In es, this message translates to:
  /// **'Código de la imagen'**
  String get captchaHint;

  /// No description provided for @captchaRequired.
  ///
  /// In es, this message translates to:
  /// **'Escribe los caracteres de la imagen'**
  String get captchaRequired;

  /// No description provided for @captchaImageLabel.
  ///
  /// In es, this message translates to:
  /// **'Imagen captcha; púlsala para cambiarla'**
  String get captchaImageLabel;

  /// No description provided for @captchaLoadFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar la imagen.'**
  String get captchaLoadFailed;

  /// No description provided for @captchaUnsupported.
  ///
  /// In es, this message translates to:
  /// **'Este sitio usa un tipo de captcha que la app no admite'**
  String get captchaUnsupported;

  /// No description provided for @twoFactorTitle.
  ///
  /// In es, this message translates to:
  /// **'Verificación en dos pasos'**
  String get twoFactorTitle;

  /// No description provided for @twoFactorHint.
  ///
  /// In es, this message translates to:
  /// **'Código de 6 dígitos'**
  String get twoFactorHint;

  /// No description provided for @twoFactorWrongCode.
  ///
  /// In es, this message translates to:
  /// **'Código incorrecto, inténtalo de nuevo'**
  String get twoFactorWrongCode;

  /// No description provided for @wrongCredentials.
  ///
  /// In es, this message translates to:
  /// **'Correo o contraseña incorrectos'**
  String get wrongCredentials;

  /// No description provided for @invalidInput.
  ///
  /// In es, this message translates to:
  /// **'Datos no válidos'**
  String get invalidInput;

  /// No description provided for @requestFailedStatus.
  ///
  /// In es, this message translates to:
  /// **'La solicitud falló ({status})'**
  String requestFailedStatus(Object status);

  /// No description provided for @connectTimeout.
  ///
  /// In es, this message translates to:
  /// **'Se agotó el tiempo de conexión; revisa tu red'**
  String get connectTimeout;

  /// No description provided for @responseTimeout.
  ///
  /// In es, this message translates to:
  /// **'El servidor tardó demasiado; inténtalo más tarde'**
  String get responseTimeout;

  /// No description provided for @connectionFailedCheckServer.
  ///
  /// In es, this message translates to:
  /// **'Sin conexión; revisa la dirección del servidor y tu red'**
  String get connectionFailedCheckServer;

  /// No description provided for @networkRequestFailed.
  ///
  /// In es, this message translates to:
  /// **'Falló la solicitud de red; reintenta'**
  String get networkRequestFailed;

  /// No description provided for @operationFailed.
  ///
  /// In es, this message translates to:
  /// **'La operación falló: {error}'**
  String operationFailed(Object error);

  /// No description provided for @serverConfigError.
  ///
  /// In es, this message translates to:
  /// **'La configuración del servidor no es válida'**
  String get serverConfigError;

  /// No description provided for @accountManagement.
  ///
  /// In es, this message translates to:
  /// **'Administrar cuentas'**
  String get accountManagement;

  /// No description provided for @noAccounts.
  ///
  /// In es, this message translates to:
  /// **'Todavía no hay cuentas vinculadas'**
  String get noAccounts;

  /// No description provided for @noAccountsHint.
  ///
  /// In es, this message translates to:
  /// **'Toca + arriba a la derecha para añadir una'**
  String get noAccountsHint;

  /// No description provided for @deleteAccount.
  ///
  /// In es, this message translates to:
  /// **'Eliminar cuenta'**
  String get deleteAccount;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Quitar de este dispositivo la sesión guardada de «{name}»?\nPara volver a entrar tendrás que escribir la contraseña.'**
  String deleteAccountConfirm(Object name);

  /// No description provided for @accountDeleted.
  ///
  /// In es, this message translates to:
  /// **'Cuenta eliminada'**
  String get accountDeleted;

  /// No description provided for @accountMissingCredentials.
  ///
  /// In es, this message translates to:
  /// **'Faltan los datos de acceso de esta cuenta; vuelve a iniciar sesión'**
  String get accountMissingCredentials;

  /// No description provided for @fingerprintSwitchPrompt.
  ///
  /// In es, this message translates to:
  /// **'Verifica tu huella para cambiar de cuenta'**
  String get fingerprintSwitchPrompt;

  /// No description provided for @trashSongsConfirm.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{¿Mover la canción seleccionada a la papelera?} other{¿Mover las {count} canciones seleccionadas a la papelera?}}'**
  String trashSongsConfirm(int count);

  /// No description provided for @itemsDeleted.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 elemento eliminado} other{{count} elementos eliminados}}'**
  String itemsDeleted(int count);

  /// No description provided for @nothingPlaying.
  ///
  /// In es, this message translates to:
  /// **'No hay nada en reproducción'**
  String get nothingPlaying;

  /// No description provided for @nothingPlayingHint.
  ///
  /// In es, this message translates to:
  /// **'Elige una canción en «Archivos» para empezar'**
  String get nothingPlayingHint;

  /// No description provided for @musicPlayer.
  ///
  /// In es, this message translates to:
  /// **'Reproductor de música'**
  String get musicPlayer;

  /// No description provided for @retry.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get retry;

  /// No description provided for @repeatAll.
  ///
  /// In es, this message translates to:
  /// **'Repetir lista'**
  String get repeatAll;

  /// No description provided for @repeatOne.
  ///
  /// In es, this message translates to:
  /// **'Repetir canción'**
  String get repeatOne;

  /// No description provided for @playInOrder.
  ///
  /// In es, this message translates to:
  /// **'En orden'**
  String get playInOrder;

  /// No description provided for @playlist.
  ///
  /// In es, this message translates to:
  /// **'Lista de reproducción'**
  String get playlist;

  /// No description provided for @longPressMultiSelect.
  ///
  /// In es, this message translates to:
  /// **'Mantén pulsado para elegir varias'**
  String get longPressMultiSelect;

  /// No description provided for @saved.
  ///
  /// In es, this message translates to:
  /// **'Guardado'**
  String get saved;

  /// No description provided for @saveFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar: {error}'**
  String saveFailed(Object error);

  /// No description provided for @downloadStarted.
  ///
  /// In es, this message translates to:
  /// **'Descargando {name}'**
  String downloadStarted(Object name);

  /// No description provided for @shareLinkCopied.
  ///
  /// In es, this message translates to:
  /// **'Enlace compartido copiado: {url}'**
  String shareLinkCopied(Object url);

  /// No description provided for @trashItemConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Mover «{name}» a la papelera?'**
  String trashItemConfirm(Object name);

  /// No description provided for @fontSize.
  ///
  /// In es, this message translates to:
  /// **'Letra'**
  String get fontSize;

  /// No description provided for @lineSpacing.
  ///
  /// In es, this message translates to:
  /// **'Interlineado'**
  String get lineSpacing;

  /// No description provided for @spacingCompact.
  ///
  /// In es, this message translates to:
  /// **'Compacto'**
  String get spacingCompact;

  /// No description provided for @spacingNormal.
  ///
  /// In es, this message translates to:
  /// **'Normal'**
  String get spacingNormal;

  /// No description provided for @spacingWide.
  ///
  /// In es, this message translates to:
  /// **'Amplio'**
  String get spacingWide;

  /// No description provided for @renamed.
  ///
  /// In es, this message translates to:
  /// **'Renombrado'**
  String get renamed;

  /// No description provided for @enterNewName.
  ///
  /// In es, this message translates to:
  /// **'Escribe el nombre nuevo'**
  String get enterNewName;

  /// No description provided for @previewUnsupported.
  ///
  /// In es, this message translates to:
  /// **'Este archivo se abre con otra aplicación de tu dispositivo. Los cambios que guardes se subirán a la nube al volver aquí'**
  String get previewUnsupported;

  /// No description provided for @openWithApp.
  ///
  /// In es, this message translates to:
  /// **'Abrir con otra aplicación'**
  String get openWithApp;

  /// No description provided for @openFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo abrir. Comprueba tu conexión y que tengas una aplicación para este tipo de archivo'**
  String get openFailed;

  /// No description provided for @textLoadFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar el texto'**
  String get textLoadFailed;

  /// No description provided for @enterContent.
  ///
  /// In es, this message translates to:
  /// **'Escribe aquí…'**
  String get enterContent;

  /// No description provided for @edit.
  ///
  /// In es, this message translates to:
  /// **'Editar'**
  String get edit;

  /// No description provided for @moveTo.
  ///
  /// In es, this message translates to:
  /// **'Mover a'**
  String get moveTo;

  /// No description provided for @moveHere.
  ///
  /// In es, this message translates to:
  /// **'Mover aquí'**
  String get moveHere;

  /// No description provided for @noSubfolders.
  ///
  /// In es, this message translates to:
  /// **'Esta carpeta no tiene subcarpetas'**
  String get noSubfolders;

  /// No description provided for @copyTo.
  ///
  /// In es, this message translates to:
  /// **'Copiar a'**
  String get copyTo;

  /// No description provided for @parentFolder.
  ///
  /// In es, this message translates to:
  /// **'Subir un nivel'**
  String get parentFolder;

  /// No description provided for @copyHere.
  ///
  /// In es, this message translates to:
  /// **'Copiar aquí'**
  String get copyHere;

  /// No description provided for @loadFailedPullToRetry.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar; desliza hacia abajo para reintentar'**
  String get loadFailedPullToRetry;

  /// No description provided for @cancelDownload.
  ///
  /// In es, this message translates to:
  /// **'Cancelar descarga'**
  String get cancelDownload;

  /// No description provided for @cancelRemoteDownloadConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Cancelar la descarga remota de «{name}»?'**
  String cancelRemoteDownloadConfirm(Object name);

  /// No description provided for @itemCancelled.
  ///
  /// In es, this message translates to:
  /// **'«{name}» cancelado'**
  String itemCancelled(Object name);

  /// No description provided for @tryAgainLater.
  ///
  /// In es, this message translates to:
  /// **'inténtalo más tarde'**
  String get tryAgainLater;

  /// No description provided for @cancelFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cancelar: {error}'**
  String cancelFailed(Object error);

  /// No description provided for @noRemoteDownloads.
  ///
  /// In es, this message translates to:
  /// **'No hay descargas remotas'**
  String get noRemoteDownloads;

  /// No description provided for @noRemoteDownloadsHint.
  ///
  /// In es, this message translates to:
  /// **'Toca el icono de arriba a la derecha y pega un enlace para descargarlo en tu nube'**
  String get noRemoteDownloadsHint;

  /// No description provided for @inProgress.
  ///
  /// In es, this message translates to:
  /// **'En curso'**
  String get inProgress;

  /// No description provided for @completedSize.
  ///
  /// In es, this message translates to:
  /// **'Completado · {size}'**
  String completedSize(Object size);

  /// No description provided for @failedReason.
  ///
  /// In es, this message translates to:
  /// **'Error: {reason}'**
  String failedReason(Object reason);

  /// No description provided for @downloadTo.
  ///
  /// In es, this message translates to:
  /// **'Descargar en'**
  String get downloadTo;

  /// No description provided for @chooseThisFolder.
  ///
  /// In es, this message translates to:
  /// **'Elegir esta carpeta'**
  String get chooseThisFolder;

  /// No description provided for @enterAtLeastOneLink.
  ///
  /// In es, this message translates to:
  /// **'Escribe al menos un enlace'**
  String get enterAtLeastOneLink;

  /// No description provided for @remoteDownloadsAdded.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 descarga remota añadida} other{{count} descargas remotas añadidas}}. Te avisaremos al terminar'**
  String remoteDownloadsAdded(int count);

  /// No description provided for @remoteDownloadStarted.
  ///
  /// In es, this message translates to:
  /// **'Descarga remota iniciada en segundo plano; te avisaremos al terminar'**
  String get remoteDownloadStarted;

  /// No description provided for @remoteDownloadName.
  ///
  /// In es, this message translates to:
  /// **'Descarga remota «{name}»'**
  String remoteDownloadName(Object name);

  /// No description provided for @createFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo crear: {error}'**
  String createFailed(Object error);

  /// No description provided for @newRemoteDownload.
  ///
  /// In es, this message translates to:
  /// **'Nueva descarga remota'**
  String get newRemoteDownload;

  /// No description provided for @remoteDownloadDescription.
  ///
  /// In es, this message translates to:
  /// **'El servidor descarga los enlaces en tu nube; admite http, magnet, BT, etc.'**
  String get remoteDownloadDescription;

  /// No description provided for @downloadLinks.
  ///
  /// In es, this message translates to:
  /// **'Enlaces de descarga'**
  String get downloadLinks;

  /// No description provided for @downloadLinksHint.
  ///
  /// In es, this message translates to:
  /// **'Escribe los enlaces, uno por línea'**
  String get downloadLinksHint;

  /// No description provided for @change.
  ///
  /// In es, this message translates to:
  /// **'Cambiar'**
  String get change;

  /// No description provided for @create.
  ///
  /// In es, this message translates to:
  /// **'Crear'**
  String get create;

  /// No description provided for @createShare.
  ///
  /// In es, this message translates to:
  /// **'Compartir enlace'**
  String get createShare;

  /// No description provided for @accessPassword.
  ///
  /// In es, this message translates to:
  /// **'Contraseña de acceso'**
  String get accessPassword;

  /// No description provided for @accessPasswordHint.
  ///
  /// In es, this message translates to:
  /// **'Vacía para que sea público'**
  String get accessPasswordHint;

  /// No description provided for @playbackFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo reproducir; revisa tu red y reintenta'**
  String get playbackFailed;

  /// No description provided for @audioLoadFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar el audio; revisa tu red y reintenta'**
  String get audioLoadFailed;

  /// No description provided for @notLoggedIn.
  ///
  /// In es, this message translates to:
  /// **'No has iniciado sesión'**
  String get notLoggedIn;

  /// No description provided for @refreshTokenMissing.
  ///
  /// In es, this message translates to:
  /// **'Falta el token de renovación de la sesión'**
  String get refreshTokenMissing;

  /// No description provided for @refreshTokenFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo renovar la sesión'**
  String get refreshTokenFailed;

  /// No description provided for @downloadInterruptedProgress.
  ///
  /// In es, this message translates to:
  /// **'Descarga interrumpida ({size} MB descargados; puedes reanudarla)'**
  String downloadInterruptedProgress(Object size);

  /// No description provided for @downloadInterrupted.
  ///
  /// In es, this message translates to:
  /// **'Descarga interrumpida'**
  String get downloadInterrupted;

  /// No description provided for @allFilesPermissionNeeded.
  ///
  /// In es, this message translates to:
  /// **'Activa «Acceso a todos los archivos» para guardar en /storage/emulated/0/cloudreve'**
  String get allFilesPermissionNeeded;

  /// No description provided for @cannotCreateAppFolder.
  ///
  /// In es, this message translates to:
  /// **'No se pudo crear la carpeta de descargas /storage/emulated/0/cloudreve'**
  String get cannotCreateAppFolder;

  /// No description provided for @itemDownloadFailed.
  ///
  /// In es, this message translates to:
  /// **'Error al descargar «{name}»: {error}'**
  String itemDownloadFailed(Object name, Object error);

  /// No description provided for @cannotCreateDownloadFolder.
  ///
  /// In es, this message translates to:
  /// **'No se pudo crear la carpeta de descargas'**
  String get cannotCreateDownloadFolder;

  /// No description provided for @networkError.
  ///
  /// In es, this message translates to:
  /// **'Error de red'**
  String get networkError;

  /// No description provided for @saveFileFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el archivo'**
  String get saveFileFailed;

  /// No description provided for @saveToSystemFolderFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar en la carpeta de descargas del sistema'**
  String get saveToSystemFolderFailed;

  /// No description provided for @sessionExpired.
  ///
  /// In es, this message translates to:
  /// **'La sesión caducó; vuelve a iniciar sesión'**
  String get sessionExpired;

  /// No description provided for @networkTimeout.
  ///
  /// In es, this message translates to:
  /// **'Se agotó el tiempo de espera'**
  String get networkTimeout;

  /// No description provided for @certificateFailed.
  ///
  /// In es, this message translates to:
  /// **'Falló la verificación del certificado'**
  String get certificateFailed;

  /// No description provided for @invalidServerResponse.
  ///
  /// In es, this message translates to:
  /// **'Respuesta no válida del servidor'**
  String get invalidServerResponse;

  /// No description provided for @connectionFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo conectar'**
  String get connectionFailed;

  /// No description provided for @fileAlreadyExists.
  ///
  /// In es, this message translates to:
  /// **'Ya existe un archivo con ese nombre en el destino'**
  String get fileAlreadyExists;

  /// No description provided for @alreadyLatestVersion.
  ///
  /// In es, this message translates to:
  /// **'Ya tienes la última versión (v{version})'**
  String alreadyLatestVersion(Object version);

  /// No description provided for @checkUpdatesFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron buscar actualizaciones; inténtalo más tarde'**
  String get checkUpdatesFailed;

  /// No description provided for @newVersionFound.
  ///
  /// In es, this message translates to:
  /// **'Nueva versión v{version}'**
  String newVersionFound(Object version);

  /// No description provided for @currentVersion.
  ///
  /// In es, this message translates to:
  /// **'Versión actual v{version}'**
  String currentVersion(Object version);

  /// No description provided for @remindLater.
  ///
  /// In es, this message translates to:
  /// **'Más tarde'**
  String get remindLater;

  /// No description provided for @updateNow.
  ///
  /// In es, this message translates to:
  /// **'Actualizar'**
  String get updateNow;

  /// No description provided for @uploadInterruptedProgress.
  ///
  /// In es, this message translates to:
  /// **'Subida interrumpida ({size} MB subidos; puedes reanudarla)'**
  String uploadInterruptedProgress(Object size);

  /// No description provided for @uploadInterrupted.
  ///
  /// In es, this message translates to:
  /// **'Subida interrumpida'**
  String get uploadInterrupted;

  /// No description provided for @uploadErrorProgress.
  ///
  /// In es, this message translates to:
  /// **'{error} ({sent}/{total} MB subidos; puedes reanudarla)'**
  String uploadErrorProgress(Object error, Object sent, Object total);

  /// No description provided for @itemUploadFailed.
  ///
  /// In es, this message translates to:
  /// **'Error al subir «{name}»: {error}'**
  String itemUploadFailed(Object name, Object error);

  /// No description provided for @backgroundTask.
  ///
  /// In es, this message translates to:
  /// **'Tarea en segundo plano'**
  String get backgroundTask;

  /// No description provided for @taskCompleted.
  ///
  /// In es, this message translates to:
  /// **'{name}: completado'**
  String taskCompleted(Object name);

  /// No description provided for @taskStatusUnknown.
  ///
  /// In es, this message translates to:
  /// **'{name}: estado desconocido; compruébalo más tarde'**
  String taskStatusUnknown(Object name);

  /// No description provided for @taskFailed.
  ///
  /// In es, this message translates to:
  /// **'{name}: error'**
  String taskFailed(Object name);

  /// No description provided for @copyFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo copiar: {error}'**
  String copyFailed(Object error);

  /// No description provided for @moveFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo mover: {error}'**
  String moveFailed(Object error);

  /// No description provided for @itemsCopied.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 elemento copiado} other{{count} elementos copiados}}'**
  String itemsCopied(int count);

  /// No description provided for @itemsMoved.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 elemento movido} other{{count} elementos movidos}}'**
  String itemsMoved(int count);

  /// No description provided for @tabDownloads.
  ///
  /// In es, this message translates to:
  /// **'Descargas'**
  String get tabDownloads;

  /// No description provided for @tabUploads.
  ///
  /// In es, this message translates to:
  /// **'Subidas'**
  String get tabUploads;

  /// No description provided for @tabComputer.
  ///
  /// In es, this message translates to:
  /// **'Computer'**
  String get tabComputer;

  /// No description provided for @computerEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay carpetas sincronizadas'**
  String get computerEmpty;

  /// No description provided for @computerEmptyHint.
  ///
  /// In es, this message translates to:
  /// **'Elige carpetas en la app de Linux o Windows y aparecerán aquí'**
  String get computerEmptyHint;

  /// No description provided for @syncFolders.
  ///
  /// In es, this message translates to:
  /// **'Carpetas sincronizadas'**
  String get syncFolders;

  /// No description provided for @syncFoldersHint.
  ///
  /// In es, this message translates to:
  /// **'Lo que cambies en estas carpetas se refleja en Cloudreve y viceversa. Los cambios tardan alrededor de un minuto.'**
  String get syncFoldersHint;

  /// No description provided for @advancedOptions.
  ///
  /// In es, this message translates to:
  /// **'Opciones avanzadas'**
  String get advancedOptions;

  /// No description provided for @autostart.
  ///
  /// In es, this message translates to:
  /// **'Iniciar al encender'**
  String get autostart;

  /// No description provided for @autostartHint.
  ///
  /// In es, this message translates to:
  /// **'Abre la app cuando inicias sesión en el equipo'**
  String get autostartHint;

  /// No description provided for @startHidden.
  ///
  /// In es, this message translates to:
  /// **'Inicio oculto'**
  String get startHidden;

  /// No description provided for @startHiddenHint.
  ///
  /// In es, this message translates to:
  /// **'Al encender, arranca sin mostrar la ventana'**
  String get startHiddenHint;

  /// No description provided for @quit.
  ///
  /// In es, this message translates to:
  /// **'Salir'**
  String get quit;

  /// No description provided for @keepRunning.
  ///
  /// In es, this message translates to:
  /// **'Seguir en segundo plano'**
  String get keepRunning;

  /// No description provided for @keepRunningHint.
  ///
  /// In es, this message translates to:
  /// **'Al cerrar la ventana, la app sigue abierta y sincronizando. Para verla o salir del todo, usa su icono en la bandeja del sistema'**
  String get keepRunningHint;

  /// No description provided for @editsUploaded.
  ///
  /// In es, this message translates to:
  /// **'Cambios de «{name}» guardados en la nube'**
  String editsUploaded(Object name);

  /// No description provided for @editsUploadFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron subir los cambios de «{name}»; se reintentará'**
  String editsUploadFailed(Object name);

  /// No description provided for @syncAddFolder.
  ///
  /// In es, this message translates to:
  /// **'Añadir carpeta'**
  String get syncAddFolder;

  /// No description provided for @syncNow.
  ///
  /// In es, this message translates to:
  /// **'Sincronizar ahora'**
  String get syncNow;

  /// No description provided for @syncPending.
  ///
  /// In es, this message translates to:
  /// **'Pendiente de sincronizar'**
  String get syncPending;

  /// No description provided for @syncChecking.
  ///
  /// In es, this message translates to:
  /// **'Buscando cambios…'**
  String get syncChecking;

  /// No description provided for @syncProgress.
  ///
  /// In es, this message translates to:
  /// **'Sincronizando {done} de {total}'**
  String syncProgress(int done, int total);

  /// No description provided for @syncUpToDate.
  ///
  /// In es, this message translates to:
  /// **'Sincronizada a las {time}'**
  String syncUpToDate(String time);

  /// No description provided for @syncStop.
  ///
  /// In es, this message translates to:
  /// **'Dejar de sincronizar'**
  String get syncStop;

  /// No description provided for @syncStopConfirm.
  ///
  /// In es, this message translates to:
  /// **'«{path}» dejará de sincronizarse. Los archivos se conservan en este equipo y en Cloudreve.'**
  String syncStopConfirm(String path);

  /// No description provided for @syncAddFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo añadir la carpeta: {error}'**
  String syncAddFailed(String error);

  /// No description provided for @syncRootNotAllowed.
  ///
  /// In es, this message translates to:
  /// **'No se puede sincronizar un disco completo'**
  String get syncRootNotAllowed;

  /// No description provided for @syncFolderOverlap.
  ///
  /// In es, this message translates to:
  /// **'Se solapa con una carpeta ya sincronizada: {path}'**
  String syncFolderOverlap(String path);

  /// No description provided for @syncFolderUnavailable.
  ///
  /// In es, this message translates to:
  /// **'La carpeta no está disponible o fue reemplazada. Si está bien, quítala y vuelve a añadirla'**
  String get syncFolderUnavailable;

  /// No description provided for @syncChangedMeanwhile.
  ///
  /// In es, this message translates to:
  /// **'Cambió durante la sincronización; se reintentará'**
  String get syncChangedMeanwhile;

  /// No description provided for @syncTypeClash.
  ///
  /// In es, this message translates to:
  /// **'Hay un archivo y una carpeta con el mismo nombre'**
  String get syncTypeClash;

  /// No description provided for @syncConflictTag.
  ///
  /// In es, this message translates to:
  /// **'conflicto'**
  String get syncConflictTag;

  /// No description provided for @syncExclude.
  ///
  /// In es, this message translates to:
  /// **'Exclusiones'**
  String get syncExclude;

  /// No description provided for @syncExcludeHint.
  ///
  /// In es, this message translates to:
  /// **'Nombres separados por comas'**
  String get syncExcludeHint;

  /// No description provided for @syncExcludeInvalid.
  ///
  /// In es, this message translates to:
  /// **'Escribe solo nombres, sin / ni \\'**
  String get syncExcludeInvalid;

  /// No description provided for @syncPaused.
  ///
  /// In es, this message translates to:
  /// **'En pausa: esta sincronización eliminaría {count} archivos'**
  String syncPaused(int count);

  /// No description provided for @syncDeleteFiles.
  ///
  /// In es, this message translates to:
  /// **'Eliminar archivos'**
  String get syncDeleteFiles;

  /// No description provided for @syncDeleteConfirm.
  ///
  /// In es, this message translates to:
  /// **'Se eliminarán {count} archivos de «{path}», en este equipo o en Cloudreve. Comprueba que sea lo que quieres.'**
  String syncDeleteConfirm(int count, Object path);

  /// No description provided for @open.
  ///
  /// In es, this message translates to:
  /// **'Abrir'**
  String get open;

  /// No description provided for @newItem.
  ///
  /// In es, this message translates to:
  /// **'Nuevo'**
  String get newItem;

  /// No description provided for @refresh.
  ///
  /// In es, this message translates to:
  /// **'Actualizar'**
  String get refresh;

  /// No description provided for @changeView.
  ///
  /// In es, this message translates to:
  /// **'Cambiar vista'**
  String get changeView;

  /// No description provided for @columnName.
  ///
  /// In es, this message translates to:
  /// **'Nombre'**
  String get columnName;

  /// No description provided for @detailsHint.
  ///
  /// In es, this message translates to:
  /// **'Selecciona un archivo para ver sus detalles'**
  String get detailsHint;

  /// No description provided for @storageUsage.
  ///
  /// In es, this message translates to:
  /// **'{used} de {total}'**
  String storageUsage(String used, String total);

  /// No description provided for @previousFile.
  ///
  /// In es, this message translates to:
  /// **'Anterior'**
  String get previousFile;

  /// No description provided for @nextFile.
  ///
  /// In es, this message translates to:
  /// **'Siguiente'**
  String get nextFile;

  /// No description provided for @waitingWifi.
  ///
  /// In es, this message translates to:
  /// **'Esperando WiFi'**
  String get waitingWifi;

  /// No description provided for @wifiOnly.
  ///
  /// In es, this message translates to:
  /// **'Transferir solo con WiFi'**
  String get wifiOnly;

  /// No description provided for @uploadTo.
  ///
  /// In es, this message translates to:
  /// **'Subir a'**
  String get uploadTo;

  /// No description provided for @uploadHere.
  ///
  /// In es, this message translates to:
  /// **'Subir aquí'**
  String get uploadHere;

  /// No description provided for @filterAll.
  ///
  /// In es, this message translates to:
  /// **'Todo'**
  String get filterAll;

  /// No description provided for @searchInFolder.
  ///
  /// In es, this message translates to:
  /// **'Solo en esta carpeta'**
  String get searchInFolder;

  /// No description provided for @dropToUpload.
  ///
  /// In es, this message translates to:
  /// **'Suelta para subir a {folder}'**
  String dropToUpload(String folder);

  /// No description provided for @dropFoldersSkipped.
  ///
  /// In es, this message translates to:
  /// **'Las carpetas todavía no se pueden arrastrar'**
  String get dropFoldersSkipped;

  /// No description provided for @tabGallery.
  ///
  /// In es, this message translates to:
  /// **'Galería'**
  String get tabGallery;

  /// No description provided for @backupOff.
  ///
  /// In es, this message translates to:
  /// **'Respaldo desactivado: toca para configurarlo'**
  String get backupOff;

  /// No description provided for @backupOn.
  ///
  /// In es, this message translates to:
  /// **'Respaldo activado · {count} álbumes → {folder}'**
  String backupOn(int count, String folder);

  /// No description provided for @galleryEmpty.
  ///
  /// In es, this message translates to:
  /// **'No hay fotos ni vídeos'**
  String get galleryEmpty;

  /// No description provided for @backupForegroundOnly.
  ///
  /// In es, this message translates to:
  /// **'En iOS solo respalda con la app abierta.'**
  String get backupForegroundOnly;

  /// No description provided for @galleryDesc.
  ///
  /// In es, this message translates to:
  /// **'Fotos y vídeos de este teléfono'**
  String get galleryDesc;

  /// No description provided for @galleryView.
  ///
  /// In es, this message translates to:
  /// **'Vista'**
  String get galleryView;

  /// No description provided for @viewDay.
  ///
  /// In es, this message translates to:
  /// **'Día'**
  String get viewDay;

  /// No description provided for @viewCompact.
  ///
  /// In es, this message translates to:
  /// **'Día compacto'**
  String get viewCompact;

  /// No description provided for @viewMonth.
  ///
  /// In es, this message translates to:
  /// **'Mes'**
  String get viewMonth;

  /// No description provided for @viewYear.
  ///
  /// In es, this message translates to:
  /// **'Año'**
  String get viewYear;

  /// No description provided for @galleryAdvanced.
  ///
  /// In es, this message translates to:
  /// **'Avanzado'**
  String get galleryAdvanced;

  /// No description provided for @galleryInNav.
  ///
  /// In es, this message translates to:
  /// **'Mostrar en la barra de navegación'**
  String get galleryInNav;

  /// No description provided for @gallerySelected.
  ///
  /// In es, this message translates to:
  /// **'{count} seleccionados'**
  String gallerySelected(int count);

  /// No description provided for @galleryShare.
  ///
  /// In es, this message translates to:
  /// **'Compartir'**
  String get galleryShare;

  /// No description provided for @galleryDetails.
  ///
  /// In es, this message translates to:
  /// **'Detalles'**
  String get galleryDetails;

  /// No description provided for @galleryDelete.
  ///
  /// In es, this message translates to:
  /// **'Eliminar del teléfono'**
  String get galleryDelete;

  /// No description provided for @galleryDeleteBody.
  ///
  /// In es, this message translates to:
  /// **'Se eliminarán {count} elementos de este teléfono. La app no comprueba que las copias sigan en la nube.'**
  String galleryDeleteBody(int count);

  /// No description provided for @galleryNotBackedUp.
  ///
  /// In es, this message translates to:
  /// **'{count} no están respaldados: se perderán.'**
  String galleryNotBackedUp(int count);

  /// No description provided for @backedUp.
  ///
  /// In es, this message translates to:
  /// **'Respaldado'**
  String get backedUp;

  /// No description provided for @notBackedUp.
  ///
  /// In es, this message translates to:
  /// **'Sin respaldar'**
  String get notBackedUp;

  /// No description provided for @backupBusy.
  ///
  /// In es, this message translates to:
  /// **'Ya hay un respaldo en curso'**
  String get backupBusy;

  /// No description provided for @backupWaitingWifi.
  ///
  /// In es, this message translates to:
  /// **'Esperando WiFi para respaldar'**
  String get backupWaitingWifi;

  /// No description provided for @galleryActionFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo completar la acción'**
  String get galleryActionFailed;

  /// No description provided for @photoBackup.
  ///
  /// In es, this message translates to:
  /// **'Respaldo de fotos'**
  String get photoBackup;

  /// No description provided for @backupHint.
  ///
  /// In es, this message translates to:
  /// **'Sube fotos y vídeos de los álbumes elegidos. Nunca borra nada.'**
  String get backupHint;

  /// No description provided for @backupDestination.
  ///
  /// In es, this message translates to:
  /// **'Carpeta de destino'**
  String get backupDestination;

  /// No description provided for @backupNow.
  ///
  /// In es, this message translates to:
  /// **'Respaldar ahora'**
  String get backupNow;

  /// No description provided for @backupUploaded.
  ///
  /// In es, this message translates to:
  /// **'{count} subidos en esta ejecución'**
  String backupUploaded(int count);

  /// No description provided for @backupPermissionHint.
  ///
  /// In es, this message translates to:
  /// **'Permite el acceso a fotos y vídeos para respaldarlos'**
  String get backupPermissionHint;

  /// No description provided for @addShareLink.
  ///
  /// In es, this message translates to:
  /// **'Añadir enlace compartido'**
  String get addShareLink;

  /// No description provided for @shareLinkHint.
  ///
  /// In es, this message translates to:
  /// **'Pega el enlace que te enviaron'**
  String get shareLinkHint;

  /// No description provided for @invalidShareLink.
  ///
  /// In es, this message translates to:
  /// **'No es un enlace compartido válido'**
  String get invalidShareLink;

  /// No description provided for @wrongSharePassword.
  ///
  /// In es, this message translates to:
  /// **'Contraseña del enlace incorrecta'**
  String get wrongSharePassword;

  /// No description provided for @shortcutCreated.
  ///
  /// In es, this message translates to:
  /// **'Acceso directo a «{name}» creado'**
  String shortcutCreated(Object name);

  /// No description provided for @shortcut.
  ///
  /// In es, this message translates to:
  /// **'Acceso directo'**
  String get shortcut;

  /// No description provided for @shortcutUnsupported.
  ///
  /// In es, this message translates to:
  /// **'No disponible para accesos directos'**
  String get shortcutUnsupported;

  /// No description provided for @autoUpdate.
  ///
  /// In es, this message translates to:
  /// **'Actualización automática'**
  String get autoUpdate;

  /// No description provided for @restartNow.
  ///
  /// In es, this message translates to:
  /// **'Reiniciar ahora'**
  String get restartNow;

  /// No description provided for @updateOnClose.
  ///
  /// In es, this message translates to:
  /// **'La actualización se instalará al cerrar la app'**
  String get updateOnClose;

  /// No description provided for @updateFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo actualizar; descárgala manualmente'**
  String get updateFailed;

  /// No description provided for @addAccount.
  ///
  /// In es, this message translates to:
  /// **'Añadir cuenta'**
  String get addAccount;

  /// No description provided for @transferSettings.
  ///
  /// In es, this message translates to:
  /// **'Ajustes de transferencia'**
  String get transferSettings;

  /// No description provided for @selectSongs.
  ///
  /// In es, this message translates to:
  /// **'Seleccionar canciones'**
  String get selectSongs;

  /// No description provided for @playbackSpeed.
  ///
  /// In es, this message translates to:
  /// **'Velocidad de reproducción'**
  String get playbackSpeed;

  /// No description provided for @pinFolder.
  ///
  /// In es, this message translates to:
  /// **'Añadir a favoritas'**
  String get pinFolder;

  /// No description provided for @unpinFolder.
  ///
  /// In es, this message translates to:
  /// **'Quitar de favoritas'**
  String get unpinFolder;

  /// No description provided for @pinnedFolders.
  ///
  /// In es, this message translates to:
  /// **'Favoritas'**
  String get pinnedFolders;

  /// No description provided for @folderPinned.
  ///
  /// In es, this message translates to:
  /// **'Añadida a favoritas'**
  String get folderPinned;

  /// No description provided for @folderUnpinned.
  ///
  /// In es, this message translates to:
  /// **'Quitada de favoritas'**
  String get folderUnpinned;

  /// No description provided for @jumpToDate.
  ///
  /// In es, this message translates to:
  /// **'Ir a una fecha'**
  String get jumpToDate;

  /// No description provided for @appLock.
  ///
  /// In es, this message translates to:
  /// **'Bloquear la app'**
  String get appLock;

  /// No description provided for @appLockDescription.
  ///
  /// In es, this message translates to:
  /// **'Pide la huella o el bloqueo del dispositivo al abrir la app y al volver después de 2 minutos'**
  String get appLockDescription;

  /// No description provided for @appLockPrompt.
  ///
  /// In es, this message translates to:
  /// **'Verifica tu identidad para continuar'**
  String get appLockPrompt;

  /// No description provided for @unlock.
  ///
  /// In es, this message translates to:
  /// **'Desbloquear'**
  String get unlock;

  /// No description provided for @twoFASection.
  ///
  /// In es, this message translates to:
  /// **'Verificación de dos factores'**
  String get twoFASection;

  /// No description provided for @enabled2FA.
  ///
  /// In es, this message translates to:
  /// **'Habilitada'**
  String get enabled2FA;

  /// No description provided for @disabled2FA.
  ///
  /// In es, this message translates to:
  /// **'Deshabilitada'**
  String get disabled2FA;

  /// No description provided for @enable2FA.
  ///
  /// In es, this message translates to:
  /// **'Activar verificación de dos factores'**
  String get enable2FA;

  /// No description provided for @disable2FA.
  ///
  /// In es, this message translates to:
  /// **'Desactivar verificación de dos factores'**
  String get disable2FA;

  /// No description provided for @scan2FA.
  ///
  /// In es, this message translates to:
  /// **'Escanea el código con tu app de autenticación (o copia la clave) y escribe el código de 6 dígitos.'**
  String get scan2FA;

  /// No description provided for @twoFACode.
  ///
  /// In es, this message translates to:
  /// **'Código de 6 dígitos'**
  String get twoFACode;

  /// No description provided for @passkeySection.
  ///
  /// In es, this message translates to:
  /// **'Clave de acceso'**
  String get passkeySection;

  /// No description provided for @addPasskey.
  ///
  /// In es, this message translates to:
  /// **'Agregar nueva credencial (en la web)'**
  String get addPasskey;

  /// No description provided for @deletePasskey.
  ///
  /// In es, this message translates to:
  /// **'Eliminar clave de acceso'**
  String get deletePasskey;

  /// No description provided for @passkeyCreated.
  ///
  /// In es, this message translates to:
  /// **'Creada: {date}'**
  String passkeyCreated(String date);

  /// No description provided for @passkeyUsed.
  ///
  /// In es, this message translates to:
  /// **'Último uso: {date}'**
  String passkeyUsed(String date);

  /// No description provided for @passkeyNeverUsed.
  ///
  /// In es, this message translates to:
  /// **'Nunca usada'**
  String get passkeyNeverUsed;

  /// No description provided for @needsPasswordLogin.
  ///
  /// In es, this message translates to:
  /// **'Para cambiar esto, inicia sesión con contraseña o usa la web.'**
  String get needsPasswordLogin;

  /// No description provided for @changePassword.
  ///
  /// In es, this message translates to:
  /// **'Cambiar contraseña'**
  String get changePassword;

  /// No description provided for @loading.
  ///
  /// In es, this message translates to:
  /// **'Cargando'**
  String get loading;

  /// No description provided for @executableNotRun.
  ///
  /// In es, this message translates to:
  /// **'No se ejecutan programas desde la app; se abrió su carpeta'**
  String get executableNotRun;

  /// No description provided for @insecureSiteTitle.
  ///
  /// In es, this message translates to:
  /// **'Conexión sin cifrar'**
  String get insecureSiteTitle;

  /// No description provided for @insecureSiteWarning.
  ///
  /// In es, this message translates to:
  /// **'Esta dirección usa http://. Tu contraseña y tus archivos podrían ser leídos por otros en la red.'**
  String get insecureSiteWarning;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
