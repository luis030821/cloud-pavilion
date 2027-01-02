// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get languageName => 'English';

  @override
  String get language => 'Language';

  @override
  String get languageDescription => 'Choose the app language';

  @override
  String get uploadSessionFailed => 'Couldn\'t create the upload session';

  @override
  String get requestFailed => 'The request failed';

  @override
  String get used => 'Used';

  @override
  String get storageSpace => 'Storage';

  @override
  String get usedSpace => 'Used space';

  @override
  String get totalCapacity => 'Total capacity';

  @override
  String get freeSpace => 'Free space';

  @override
  String updatedAt(Object time) {
    return 'Updated: $time';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get ok => 'OK';

  @override
  String get sortBy => 'Sort by';

  @override
  String get switchToAscending => 'Switch to ascending order';

  @override
  String get switchToDescending => 'Switch to descending order';

  @override
  String get loadDetailsFailed => 'Couldn\'t load the details';

  @override
  String get type => 'Type';

  @override
  String get folder => 'Folder';

  @override
  String fileOfType(Object ext) {
    return '$ext file';
  }

  @override
  String get file => 'File';

  @override
  String get size => 'Size';

  @override
  String get createdTime => 'Created';

  @override
  String get modifiedTime => 'Modified';

  @override
  String get path => 'Path';

  @override
  String get shareStatus => 'Sharing';

  @override
  String get shared => 'Shared';

  @override
  String get notShared => 'Not shared';

  @override
  String get uploadedBy => 'Uploaded by';

  @override
  String get storagePolicy => 'Storage policy';

  @override
  String get versionHistory => 'Version history';

  @override
  String get versionCurrent => 'Current version';

  @override
  String get versionActions => 'Version actions';

  @override
  String get restoreVersion => 'Restore as current';

  @override
  String restoreVersionConfirm(Object time) {
    return 'The version from $time will become the current content of this file.';
  }

  @override
  String get versionRestored => 'Version restored';

  @override
  String get deleteVersion => 'Delete version';

  @override
  String deleteVersionConfirm(Object time) {
    return 'The version from $time will be permanently deleted. This cannot be undone.';
  }

  @override
  String get versionDeleted => 'Version deleted';

  @override
  String get tags => 'Tags';

  @override
  String get addTag => 'Add tag';

  @override
  String get tagName => 'Tag name';

  @override
  String removeTag(Object name) {
    return 'Remove tag $name';
  }

  @override
  String get copyDirectLink => 'Copy direct link';

  @override
  String get directLinkConfirm =>
      'Creating a direct link makes this file publicly accessible: anyone who has the link can download it without signing in.';

  @override
  String get directLinkNotAllowed =>
      'Your user group is not allowed to create direct links';

  @override
  String requestFailedCode(Object code) {
    return 'The request failed (code: $code)';
  }

  @override
  String get sessionExpiredToast => 'Your session expired; log in again';

  @override
  String get systemError => 'System error';

  @override
  String get musicPlayback => 'Music playback';

  @override
  String get appName => 'CloudPavilion';

  @override
  String get remoteDownloadTask => 'Remote download task';

  @override
  String get statusQueued => 'Queued';

  @override
  String get statusDownloading => 'Downloading';

  @override
  String get statusTransferring => 'Transferring';

  @override
  String get statusSeeding => 'Seeding';

  @override
  String get statusProcessing => 'Processing';

  @override
  String get statusCompleted => 'Completed';

  @override
  String get statusFailed => 'Failed';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get statusUnknown => 'Unknown status';

  @override
  String get unknownError => 'Unknown error';

  @override
  String get download => 'Download';

  @override
  String get share => 'Share';

  @override
  String get delete => 'Delete';

  @override
  String get more => 'More';

  @override
  String get moreActions => 'More actions';

  @override
  String get rename => 'Rename';

  @override
  String get moveOrCopy => 'Move / Copy';

  @override
  String get details => 'Details';

  @override
  String get detailsSingleOnly => 'Select a single file to see its details';

  @override
  String get folderDownloadUnsupported => 'Folders can\'t be downloaded yet';

  @override
  String downloadsAddedPartial(int count, int failed, Object error) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count downloads added',
      one: '1 download added',
    );
    return '$_temp0, $failed failed ($error)';
  }

  @override
  String downloadsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count downloads added',
      one: '1 download added',
    );
    return '$_temp0';
  }

  @override
  String get deleteSelected => 'Delete selection';

  @override
  String trashItemsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Move the $count selected items to the trash?',
      one: 'Move the selected item to the trash?',
    );
    return '$_temp0';
  }

  @override
  String get fileInUse => 'File in use';

  @override
  String get fileInUseMessage =>
      'Some files are in use and can\'t be deleted. If you own them, you can force unlock and retry.';

  @override
  String deleteFailed(Object error) {
    return 'Couldn\'t delete: $error';
  }

  @override
  String fileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String sharesCreatedPartial(int count, int failed, Object error) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count links created',
      one: '1 link created',
    );
    return '$_temp0, $failed failed ($error). Copied to the clipboard';
  }

  @override
  String sharesCreated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count links created and copied',
      one: 'Link created and copied',
    );
    return '$_temp0';
  }

  @override
  String createShareFailed(Object error) {
    return 'Couldn\'t share: $error';
  }

  @override
  String get copy => 'Copy';

  @override
  String get move => 'Move';

  @override
  String get renameSingleOnly => 'Select a single file to rename it';

  @override
  String get newName => 'New name';

  @override
  String renameFailed(Object error) {
    return 'Couldn\'t rename: $error';
  }

  @override
  String get moveIntoSelfError =>
      'You can\'t move an item into itself or its subfolders';

  @override
  String get sameFolderError =>
      'The destination folder is the same as the source';

  @override
  String get passwordTooShort => 'Password must be at least 6 characters';

  @override
  String get passwordMismatch => 'Passwords do not match';

  @override
  String get passwordChanged => 'Password changed; log in again';

  @override
  String passwordChangeFailed(Object error) {
    return 'Couldn\'t change the password: $error';
  }

  @override
  String get privacySecurity => 'Privacy and security';

  @override
  String get passwordSection => 'Password';

  @override
  String get currentPassword => 'Current password';

  @override
  String get newPasswordHint => 'New password (at least 6 characters)';

  @override
  String get confirmNewPassword => 'Confirm the new password';

  @override
  String get saving => 'Saving…';

  @override
  String get saveNewPassword => 'Save password';

  @override
  String get fingerprintProtection => 'Fingerprint protection';

  @override
  String get fingerprintForSwitch =>
      'Ask for fingerprint when switching accounts';

  @override
  String get fingerprintDescription =>
      'When on, you have to verify your fingerprint to switch accounts in “Manage accounts”, so nobody else can get into the accounts saved on this device';

  @override
  String get noCacheToClear => 'There is no cache to clear';

  @override
  String get clearCache => 'Clear cache';

  @override
  String clearCacheConfirm(Object size) {
    return 'This clears $size of cache (thumbnails, saved music, etc.). It will be loaded again when needed. Continue?';
  }

  @override
  String get clear => 'Clear';

  @override
  String cacheCleared(Object size) {
    return 'Cache cleared: $size';
  }

  @override
  String get myAccount => 'My account';

  @override
  String get supportQrMessage =>
      'If you like the app, you can support it by scanning the code';

  @override
  String get thanksForSupport => 'Thanks for your support';

  @override
  String get noNickname => 'No nickname';

  @override
  String get appearance => 'Appearance';

  @override
  String get myShares => 'My links';

  @override
  String get moreSettings => 'More settings';

  @override
  String get projectPage => 'Project page';

  @override
  String get downloadPath => 'Download folder';

  @override
  String get checkUpdates => 'Check for updates';

  @override
  String get supportDeveloper => 'Support the developer';

  @override
  String get appearanceDescription => 'Choose the display mode';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get followSystem => 'Follow system';

  @override
  String get downloadPathDescription => 'Choose where to save downloaded files';

  @override
  String get systemDownloadFolder => 'System downloads';

  @override
  String get systemDownloadFolderDescription =>
      'Saves files in the system Download folder';

  @override
  String get appFolder => 'App folder';

  @override
  String get appFolderDescription =>
      'Creates a cloudreve folder at the root of the phone storage for downloads';

  @override
  String get permissionRequired => 'Permission required';

  @override
  String get allFilesPermissionMessage =>
      'To save in /storage/emulated/0/cloudreve you need to turn on the “All files access” permission. Open settings?';

  @override
  String get grantPermission => 'Grant permission';

  @override
  String get logOut => 'Log out';

  @override
  String get logOutConfirm =>
      'Are you sure you want to log out?\nAll running tasks, such as uploads and downloads, will stop\nOffline files will be removed from this device';

  @override
  String get avatarFallback => 'C';

  @override
  String get tabFiles => 'Files';

  @override
  String get tabCategories => 'Categories';

  @override
  String get tabTransfers => 'Transfers';

  @override
  String get tabAccount => 'Account';

  @override
  String get images => 'Images';

  @override
  String get videos => 'Videos';

  @override
  String get music => 'Music';

  @override
  String get documents => 'Docs';

  @override
  String get categoriesSubtitle => 'Quickly filter by file type';

  @override
  String get pullToRetry => 'pull down to retry';

  @override
  String loadFailed(Object error) {
    return 'Couldn\'t load: $error';
  }

  @override
  String get loadMoreFailedRetry => 'Couldn\'t load more; try again';

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String get selectAll => 'All';

  @override
  String get noFiles => 'No files';

  @override
  String get noFilesInCategory => 'No files in this category yet';

  @override
  String get allFiles => 'All files';

  @override
  String get sortDefault => 'Default';

  @override
  String get sortByName => 'By name';

  @override
  String get sortBySize => 'By size';

  @override
  String get sortByModified => 'By date modified';

  @override
  String get parallelUploads => 'Parallel uploads';

  @override
  String get parallelUploadsDescription =>
      'Upload tasks running at once (1~20); a higher value speeds up the queue';

  @override
  String parallelUploadsValue(int count) {
    return '$count';
  }

  @override
  String get save => 'Save';

  @override
  String get transfersSubtitle => 'Your downloads and uploads';

  @override
  String get noDownloads => 'No downloads';

  @override
  String get noDownloadsHint => 'Pick files in “Files” to start downloading';

  @override
  String get noUploads => 'No uploads';

  @override
  String get noUploadsHint => 'Tap upload in “Files” to start';

  @override
  String downloadFailed(Object error) {
    return 'Download failed: $error';
  }

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Resume';

  @override
  String nameConflictMessage(String name) {
    return '“$name” already exists. Replacing uploads a new version; the old one is kept if version history is on.';
  }

  @override
  String nameConflictFolderMessage(String name) {
    return '“$name” already exists as a folder or shortcut, so it can\'t be replaced.';
  }

  @override
  String get replaceFile => 'Replace';

  @override
  String get keepBoth => 'Keep both';

  @override
  String get skipFile => 'Skip';

  @override
  String applyToAll(int count) {
    return 'Apply to all $count conflicts';
  }

  @override
  String get uploadNameConflict =>
      'The name is taken or the file changed on the server. Resume to choose what to do';

  @override
  String get uploadCompleted => 'Upload completed';

  @override
  String uploadFailed(Object error) {
    return 'Upload failed: $error';
  }

  @override
  String get pausedRestart => 'Paused: resuming starts over';

  @override
  String pausedProgress(Object done, Object total) {
    return 'Paused: $done / $total';
  }

  @override
  String pausedAmount(Object done) {
    return 'Paused: $done';
  }

  @override
  String get paused => 'Paused';

  @override
  String get clearHistory => 'Clear history';

  @override
  String get clearHistoryConfirm =>
      'Remove all finished records, including failed and cancelled ones? Running tasks are kept.';

  @override
  String get emptyAction => 'Empty';

  @override
  String get emptyFolder => 'Nothing here';

  @override
  String get emptyFolderHint => 'Upload your first file to get started';

  @override
  String get uploadFiles => 'Upload files';

  @override
  String get uploadFolder => 'Upload folder';

  @override
  String unreadableSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items couldn\'t be read and were skipped',
      one: '1 item couldn\'t be read and was skipped',
    );
    return '$_temp0';
  }

  @override
  String get quickActions => 'Quick actions';

  @override
  String get newFolder => 'New folder';

  @override
  String get newFile => 'New file';

  @override
  String get remoteDownload => 'Remote download';

  @override
  String get myFiles => 'My files';

  @override
  String get pleaseRetry => 'try again';

  @override
  String loadMoreFailed(Object error) {
    return 'Couldn\'t load more: $error';
  }

  @override
  String folderWithTime(Object time) {
    return 'Folder · $time';
  }

  @override
  String get compressToZip => 'Compress to ZIP';

  @override
  String get extract => 'Extract';

  @override
  String extractConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Extract the $count selected archives into the chosen folder?',
      one: 'Extract the selected archive into the chosen folder?',
    );
    return '$_temp0';
  }

  @override
  String get extractTo => 'Extract to';

  @override
  String get extractHere => 'Extract here';

  @override
  String extractTask(Object name) {
    return 'Extract $name';
  }

  @override
  String get extractStarted =>
      'Extraction started in the background; we\'ll let you know when it finishes';

  @override
  String get downloadAsZip => 'Download as ZIP';

  @override
  String downloadAsZipConfirm(Object name) {
    return 'Compress “$name” to ZIP and download it automatically?';
  }

  @override
  String get zipDownloadStarted =>
      'Compression started; the download will begin when it finishes';

  @override
  String get zipFailedRetry => 'Couldn\'t compress; try again later';

  @override
  String downloadStartedZip(Object name) {
    return 'Downloading $name.zip';
  }

  @override
  String zipDownloadFailed(Object error) {
    return 'Couldn\'t download the ZIP: $error';
  }

  @override
  String get archiveIncomplete => 'The server didn\'t deliver a complete ZIP';

  @override
  String get compressTo => 'Compress to';

  @override
  String get compressHere => 'Compress here';

  @override
  String get zipName => 'ZIP name';

  @override
  String compressTask(Object name) {
    return 'Compress $name';
  }

  @override
  String compressFailed(Object error) {
    return 'Couldn\'t start compression: $error';
  }

  @override
  String get compressStarted =>
      'Compression started in the background; we\'ll let you know when it finishes';

  @override
  String get folderName => 'Folder name';

  @override
  String createFolderFailed(Object error) {
    return 'Couldn\'t create the folder: $error';
  }

  @override
  String uploadsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uploads added',
      one: '1 upload added',
    );
    return '$_temp0. Check progress in “Transfers”';
  }

  @override
  String get fileNameHint => 'File name (e.g. notes.txt)';

  @override
  String get defaultFileName => 'New file.txt';

  @override
  String createFileFailed(Object error) {
    return 'Couldn\'t create the file: $error';
  }

  @override
  String itemCreated(Object name) {
    return '“$name” created';
  }

  @override
  String get searchFiles => 'Search files';

  @override
  String get searchPrompt => 'Type to search files';

  @override
  String get searchPromptHint => 'Searches all files on this server';

  @override
  String get recentSearches => 'Recent searches';

  @override
  String get noSearchResults => 'No files found';

  @override
  String get noSearchResultsHint => 'Try another word';

  @override
  String linkCopied(Object url) {
    return 'Link copied: $url';
  }

  @override
  String get deleteShare => 'Delete link';

  @override
  String deleteShareConfirm(Object name) {
    return 'Delete the share link for “$name”?';
  }

  @override
  String get shareDeleted => 'Link deleted';

  @override
  String get shareExpired => 'Expired';

  @override
  String get shareNoExpiry => 'No expiry';

  @override
  String shareExpiresOn(Object year, Object month, Object day) {
    return 'Until $month/$day/$year';
  }

  @override
  String downloadsRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count downloads left',
      one: '1 download left',
    );
    return '$_temp0';
  }

  @override
  String downloadsMade(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count downloads',
      one: '1 download',
    );
    return '$_temp0';
  }

  @override
  String get editShare => 'Edit link';

  @override
  String get accessPasswordReadOnly => 'The access password can\'t be changed';

  @override
  String get expiry => 'Expiry';

  @override
  String get expiryNever => 'Never';

  @override
  String get expiryOneDay => '1 day';

  @override
  String get expirySevenDays => '7 days';

  @override
  String get expiryThirtyDays => '30 days';

  @override
  String get expireAfterDownloads => 'Expire after downloads';

  @override
  String get downloadLimit => 'Allowed downloads';

  @override
  String get downloadLimitHint => 'Expires when the limit is reached';

  @override
  String loadShareFailed(Object error) {
    return 'Couldn\'t load the link details: $error';
  }

  @override
  String get shareUnavailable =>
      'The link expired or the file is no longer available; delete it and create another';

  @override
  String get shareSourceMissing =>
      'Couldn\'t edit: the source file was not found';

  @override
  String get shareUpdated => 'Link updated';

  @override
  String editFailed(Object error) {
    return 'Couldn\'t edit: $error';
  }

  @override
  String get allShares => 'All links';

  @override
  String get sortByTime => 'By date';

  @override
  String get sortByViews => 'By views';

  @override
  String get sortByExpired => 'By expiry';

  @override
  String get noShares => 'No shared links';

  @override
  String get noSharesHint => 'Long-press a file in “Files” to share it';

  @override
  String visitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count views',
      one: '1 view',
    );
    return '$_temp0';
  }

  @override
  String get copyLink => 'Copy link';

  @override
  String restoreFailed(Object error) {
    return 'Couldn\'t restore: $error';
  }

  @override
  String itemRestored(Object name) {
    return '“$name” restored';
  }

  @override
  String get deleteForever => 'Delete forever';

  @override
  String deleteForeverConfirm(Object name) {
    return 'Delete “$name” forever? This can\'t be undone';
  }

  @override
  String itemDeletedForever(Object name) {
    return '“$name” deleted forever';
  }

  @override
  String get emptyTrash => 'Empty trash';

  @override
  String emptyTrashConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Permanently delete the $count items in the trash?',
      one: 'Permanently delete the only item in the trash?',
    );
    return '$_temp0 This can\'t be undone';
  }

  @override
  String get trashEmptied => 'Trash emptied';

  @override
  String get trash => 'Trash';

  @override
  String get sortByDeleted => 'By date deleted';

  @override
  String get trashIsEmpty => 'The trash is empty';

  @override
  String get trashIsEmptyHint =>
      'Deleted files land here and are removed after 30 days';

  @override
  String get offlineTitle => 'Available offline';

  @override
  String get offlineKeep => 'Keep available offline';

  @override
  String get offlineRemove => 'Remove offline copy';

  @override
  String get offlineDownloading => 'Downloading for offline use…';

  @override
  String get offlineReady => 'Available offline';

  @override
  String get offlinePending => 'Couldn\'t download yet; it will be retried';

  @override
  String get offlineFoldersIgnored =>
      'Folders can\'t be kept offline; only files';

  @override
  String get offlineKeptEdits =>
      'It has changes not yet uploaded, so the local copy is kept until they are';

  @override
  String get offlineEmpty => 'No offline files';

  @override
  String get offlineEmptyHint =>
      'Choose “Keep available offline” on a file to open it without a connection';

  @override
  String get offlineNotDownloaded => 'Not downloaded yet';

  @override
  String get offlineGone => 'No longer in the cloud';

  @override
  String get offlineCannotOpen =>
      'This type of file can\'t be opened offline on this device';

  @override
  String get logIn => 'Log in';

  @override
  String get serverAddress => 'Server address';

  @override
  String get email => 'Email';

  @override
  String get emailHint => 'Email address';

  @override
  String get password => 'Password';

  @override
  String get passwordHint => 'Your password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String movedToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items moved to the trash',
      one: '1 item moved to the trash',
    );
    return '$_temp0';
  }

  @override
  String get view => 'View';

  @override
  String get restore => 'Restore';

  @override
  String itemsRestored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items restored',
      one: '1 item restored',
    );
    return '$_temp0';
  }

  @override
  String itemsDeletedForever(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items deleted forever',
      one: '1 item deleted forever',
    );
    return '$_temp0';
  }

  @override
  String deleteForeverManyConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count items forever?',
      one: 'Delete 1 item forever?',
    );
    return '$_temp0 This cannot be undone';
  }

  @override
  String get manageAccounts => 'Manage accounts';

  @override
  String get logInWithBrowser => 'Sign in with passkey (browser)';

  @override
  String get browserLoginDone => 'Done. You can return to the app.';

  @override
  String get emailRequired => 'Enter your email';

  @override
  String get passwordRequired => 'Enter your password';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get createAccount => 'Create account';

  @override
  String get registerDisabled => 'This site does not allow registration';

  @override
  String get accountCreated => 'Account created. You can now sign in';

  @override
  String get activationEmailSent =>
      'We sent you an email to activate your account';

  @override
  String get emailInUse => 'That email is already registered';

  @override
  String get resetEmailSent => 'We sent you an email to reset your password';

  @override
  String get passwordConfirm => 'Confirm password';

  @override
  String get searchContent => 'Search in content';

  @override
  String get openInOffice => 'Open in Office';

  @override
  String get officeUnavailable =>
      'The site\'s online editor is not available for this file';

  @override
  String get captchaHint => 'Code in the image';

  @override
  String get captchaRequired => 'Enter the characters in the image';

  @override
  String get captchaImageLabel => 'Captcha image; activate to get a new one';

  @override
  String get captchaLoadFailed => 'Couldn\'t load the image.';

  @override
  String get captchaUnsupported =>
      'This site uses a captcha type the app doesn\'t support';

  @override
  String get twoFactorTitle => 'Two-step verification';

  @override
  String get twoFactorHint => '6-digit code';

  @override
  String get twoFactorWrongCode => 'Wrong code, try again';

  @override
  String get wrongCredentials => 'Wrong email or password';

  @override
  String get invalidInput => 'Invalid input';

  @override
  String requestFailedStatus(Object status) {
    return 'The request failed ($status)';
  }

  @override
  String get connectTimeout => 'The connection timed out; check your network';

  @override
  String get responseTimeout => 'The server took too long; try again later';

  @override
  String get connectionFailedCheckServer =>
      'No connection; check the server address and your network';

  @override
  String get networkRequestFailed => 'The network request failed; try again';

  @override
  String operationFailed(Object error) {
    return 'The operation failed: $error';
  }

  @override
  String get serverConfigError => 'The server configuration is not valid';

  @override
  String get accountManagement => 'Manage accounts';

  @override
  String get noAccounts => 'No linked accounts yet';

  @override
  String get noAccountsHint => 'Tap + at the top right to add one';

  @override
  String get deleteAccount => 'Remove account';

  @override
  String deleteAccountConfirm(Object name) {
    return 'Remove the saved session of “$name” from this device?\nTo sign in again you\'ll have to enter the password.';
  }

  @override
  String get accountDeleted => 'Account removed';

  @override
  String get accountMissingCredentials =>
      'The sign-in data for this account is missing; log in again';

  @override
  String get fingerprintSwitchPrompt =>
      'Verify your fingerprint to switch accounts';

  @override
  String trashSongsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Move the $count selected songs to the trash?',
      one: 'Move the selected song to the trash?',
    );
    return '$_temp0';
  }

  @override
  String itemsDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items deleted',
      one: '1 item deleted',
    );
    return '$_temp0';
  }

  @override
  String get nothingPlaying => 'Nothing is playing';

  @override
  String get nothingPlayingHint => 'Pick a song in “Files” to start';

  @override
  String get musicPlayer => 'Music player';

  @override
  String get retry => 'Retry';

  @override
  String get repeatAll => 'Repeat all';

  @override
  String get repeatOne => 'Repeat one';

  @override
  String get playInOrder => 'In order';

  @override
  String get playlist => 'Playlist';

  @override
  String get longPressMultiSelect => 'Long-press to select several';

  @override
  String get saved => 'Saved';

  @override
  String saveFailed(Object error) {
    return 'Couldn\'t save: $error';
  }

  @override
  String downloadStarted(Object name) {
    return 'Downloading $name';
  }

  @override
  String shareLinkCopied(Object url) {
    return 'Share link copied: $url';
  }

  @override
  String trashItemConfirm(Object name) {
    return 'Move “$name” to the trash?';
  }

  @override
  String get fontSize => 'Font size';

  @override
  String get lineSpacing => 'Line spacing';

  @override
  String get spacingCompact => 'Compact';

  @override
  String get spacingNormal => 'Normal';

  @override
  String get spacingWide => 'Wide';

  @override
  String get renamed => 'Renamed';

  @override
  String get enterNewName => 'Enter the new name';

  @override
  String get previewUnsupported =>
      'This file opens in another app on your device. Changes you save are uploaded to the cloud when you come back here';

  @override
  String get openWithApp => 'Open with another app';

  @override
  String get openFailed =>
      'Couldn\'t open it. Check your connection and that you have an app for this file type';

  @override
  String get textLoadFailed => 'Couldn\'t load the text';

  @override
  String get enterContent => 'Type here…';

  @override
  String get edit => 'Edit';

  @override
  String get moveTo => 'Move to';

  @override
  String get moveHere => 'Move here';

  @override
  String get noSubfolders => 'This folder has no subfolders';

  @override
  String get copyTo => 'Copy to';

  @override
  String get parentFolder => 'Up one level';

  @override
  String get copyHere => 'Copy here';

  @override
  String get loadFailedPullToRetry => 'Couldn\'t load; pull down to retry';

  @override
  String get cancelDownload => 'Cancel download';

  @override
  String cancelRemoteDownloadConfirm(Object name) {
    return 'Cancel the remote download of “$name”?';
  }

  @override
  String itemCancelled(Object name) {
    return '“$name” cancelled';
  }

  @override
  String get tryAgainLater => 'try again later';

  @override
  String cancelFailed(Object error) {
    return 'Couldn\'t cancel: $error';
  }

  @override
  String get noRemoteDownloads => 'No remote downloads';

  @override
  String get noRemoteDownloadsHint =>
      'Tap the icon at the top right and paste a link to download it to your cloud';

  @override
  String get inProgress => 'In progress';

  @override
  String completedSize(Object size) {
    return 'Completed · $size';
  }

  @override
  String failedReason(Object reason) {
    return 'Failed: $reason';
  }

  @override
  String get downloadTo => 'Download to';

  @override
  String get chooseThisFolder => 'Choose this folder';

  @override
  String get enterAtLeastOneLink => 'Enter at least one link';

  @override
  String remoteDownloadsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count remote downloads added',
      one: '1 remote download added',
    );
    return '$_temp0. We\'ll let you know when done';
  }

  @override
  String get remoteDownloadStarted =>
      'Remote download started in the background; we\'ll let you know when it finishes';

  @override
  String remoteDownloadName(Object name) {
    return 'Remote download “$name”';
  }

  @override
  String createFailed(Object error) {
    return 'Couldn\'t create: $error';
  }

  @override
  String get newRemoteDownload => 'New remote download';

  @override
  String get remoteDownloadDescription =>
      'The server downloads the links into your cloud; supports http, magnet, BT, etc.';

  @override
  String get downloadLinks => 'Download links';

  @override
  String get downloadLinksHint => 'Enter the links, one per line';

  @override
  String get change => 'Change';

  @override
  String get create => 'Create';

  @override
  String get createShare => 'Share link';

  @override
  String get accessPassword => 'Access password';

  @override
  String get accessPasswordHint => 'Leave empty to make it public';

  @override
  String get playbackFailed =>
      'Couldn\'t play; check your network and try again';

  @override
  String get audioLoadFailed =>
      'Couldn\'t load the audio; check your network and try again';

  @override
  String get notLoggedIn => 'You\'re not logged in';

  @override
  String get refreshTokenMissing => 'The session refresh token is missing';

  @override
  String get refreshTokenFailed => 'Couldn\'t renew the session';

  @override
  String downloadInterruptedProgress(Object size) {
    return 'Download interrupted ($size MB downloaded; you can resume it)';
  }

  @override
  String get downloadInterrupted => 'Download interrupted';

  @override
  String get allFilesPermissionNeeded =>
      'Turn on “All files access” to save in /storage/emulated/0/cloudreve';

  @override
  String get cannotCreateAppFolder =>
      'Couldn\'t create the download folder /storage/emulated/0/cloudreve';

  @override
  String itemDownloadFailed(Object name, Object error) {
    return 'Couldn\'t download “$name”: $error';
  }

  @override
  String get cannotCreateDownloadFolder =>
      'Couldn\'t create the download folder';

  @override
  String get networkError => 'Network error';

  @override
  String get saveFileFailed => 'Couldn\'t save the file';

  @override
  String get saveToSystemFolderFailed =>
      'Couldn\'t save to the system download folder';

  @override
  String get sessionExpired => 'Your session expired; log in again';

  @override
  String get networkTimeout => 'The request timed out';

  @override
  String get certificateFailed => 'Certificate verification failed';

  @override
  String get invalidServerResponse => 'Invalid response from the server';

  @override
  String get connectionFailed => 'Couldn\'t connect';

  @override
  String get fileAlreadyExists =>
      'A file with that name already exists in the destination';

  @override
  String alreadyLatestVersion(Object version) {
    return 'You already have the latest version (v$version)';
  }

  @override
  String get checkUpdatesFailed =>
      'Couldn\'t check for updates; try again later';

  @override
  String newVersionFound(Object version) {
    return 'New version v$version';
  }

  @override
  String currentVersion(Object version) {
    return 'Current version v$version';
  }

  @override
  String get remindLater => 'Later';

  @override
  String get updateNow => 'Update';

  @override
  String uploadInterruptedProgress(Object size) {
    return 'Upload interrupted ($size MB uploaded; you can resume it)';
  }

  @override
  String get uploadInterrupted => 'Upload interrupted';

  @override
  String uploadErrorProgress(Object error, Object sent, Object total) {
    return '$error ($sent/$total MB uploaded; you can resume it)';
  }

  @override
  String itemUploadFailed(Object name, Object error) {
    return 'Couldn\'t upload “$name”: $error';
  }

  @override
  String get backgroundTask => 'Background task';

  @override
  String taskCompleted(Object name) {
    return '$name: completed';
  }

  @override
  String taskStatusUnknown(Object name) {
    return '$name: unknown status; check later';
  }

  @override
  String taskFailed(Object name) {
    return '$name: failed';
  }

  @override
  String copyFailed(Object error) {
    return 'Couldn\'t copy: $error';
  }

  @override
  String moveFailed(Object error) {
    return 'Couldn\'t move: $error';
  }

  @override
  String itemsCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items copied',
      one: '1 item copied',
    );
    return '$_temp0';
  }

  @override
  String itemsMoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items moved',
      one: '1 item moved',
    );
    return '$_temp0';
  }

  @override
  String get tabDownloads => 'Downloads';

  @override
  String get tabUploads => 'Uploads';

  @override
  String get tabComputer => 'Computer';

  @override
  String get computerEmpty => 'No synced folders yet';

  @override
  String get computerEmptyHint =>
      'Choose folders in the Linux or Windows app and they\'ll show up here';

  @override
  String get syncFolders => 'Synced folders';

  @override
  String get syncFoldersHint =>
      'Changes in these folders are mirrored in Cloudreve and vice versa. They take about a minute.';

  @override
  String get advancedOptions => 'Advanced options';

  @override
  String get autostart => 'Start at login';

  @override
  String get autostartHint => 'Opens the app when you sign in to the computer';

  @override
  String get startHidden => 'Start hidden';

  @override
  String get startHiddenHint => 'At startup, run without showing the window';

  @override
  String get quit => 'Quit';

  @override
  String get keepRunning => 'Keep running in the background';

  @override
  String get keepRunningHint =>
      'Closing the window leaves the app open and syncing. Use its tray icon to show it or quit';

  @override
  String editsUploaded(Object name) {
    return 'Changes to “$name” saved to the cloud';
  }

  @override
  String editsUploadFailed(Object name) {
    return 'Couldn\'t upload the changes to “$name”; it will be retried';
  }

  @override
  String get syncAddFolder => 'Add folder';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncPending => 'Waiting to sync';

  @override
  String get syncChecking => 'Checking for changes…';

  @override
  String syncProgress(int done, int total) {
    return 'Syncing $done of $total';
  }

  @override
  String syncUpToDate(String time) {
    return 'Synced at $time';
  }

  @override
  String get syncStop => 'Stop syncing';

  @override
  String syncStopConfirm(String path) {
    return '“$path” will stop syncing. The files are kept on this computer and in Cloudreve.';
  }

  @override
  String syncAddFailed(String error) {
    return 'Couldn\'t add the folder: $error';
  }

  @override
  String get syncRootNotAllowed => 'A whole drive can\'t be synced';

  @override
  String syncFolderOverlap(String path) {
    return 'Overlaps with a folder already synced: $path';
  }

  @override
  String get syncFolderUnavailable =>
      'The folder is unavailable or was replaced. If it\'s fine, remove it and add it again';

  @override
  String get syncChangedMeanwhile => 'Changed during sync; it will be retried';

  @override
  String get syncTypeClash => 'A file and a folder have the same name';

  @override
  String get syncConflictTag => 'conflict';

  @override
  String get syncExclude => 'Exclusions';

  @override
  String get syncExcludeHint => 'Names separated by commas';

  @override
  String get syncExcludeInvalid => 'Enter plain names, without / or \\';

  @override
  String syncPaused(int count) {
    return 'Paused: this sync would delete $count files';
  }

  @override
  String get syncDeleteFiles => 'Delete files';

  @override
  String syncDeleteConfirm(int count, Object path) {
    return '$count files of “$path” will be deleted, on this computer or in Cloudreve. Make sure that is what you want.';
  }

  @override
  String get open => 'Open';

  @override
  String get newItem => 'New';

  @override
  String get refresh => 'Refresh';

  @override
  String get changeView => 'Change view';

  @override
  String get columnName => 'Name';

  @override
  String get detailsHint => 'Select a file to see its details';

  @override
  String storageUsage(String used, String total) {
    return '$used of $total';
  }

  @override
  String get previousFile => 'Previous';

  @override
  String get nextFile => 'Next';

  @override
  String get waitingWifi => 'Waiting for WiFi';

  @override
  String get wifiOnly => 'Transfer on WiFi only';

  @override
  String get uploadTo => 'Upload to';

  @override
  String get uploadHere => 'Upload here';

  @override
  String get filterAll => 'All';

  @override
  String get searchInFolder => 'This folder only';

  @override
  String dropToUpload(String folder) {
    return 'Drop to upload to $folder';
  }

  @override
  String get dropFoldersSkipped => 'Folders can\'t be dropped yet';

  @override
  String get tabGallery => 'Gallery';

  @override
  String get backupOff => 'Backup is off: tap to set it up';

  @override
  String backupOn(int count, String folder) {
    return 'Backup on · $count albums → $folder';
  }

  @override
  String get galleryEmpty => 'No photos or videos';

  @override
  String get backupForegroundOnly =>
      'On iOS it only backs up while the app is open.';

  @override
  String get galleryDesc => 'Photos and videos on this phone';

  @override
  String get galleryView => 'View';

  @override
  String get viewDay => 'Day';

  @override
  String get viewCompact => 'Compact day';

  @override
  String get viewMonth => 'Month';

  @override
  String get viewYear => 'Year';

  @override
  String get galleryAdvanced => 'Advanced';

  @override
  String get galleryInNav => 'Show in the navigation bar';

  @override
  String gallerySelected(int count) {
    return '$count selected';
  }

  @override
  String get galleryShare => 'Share';

  @override
  String get galleryDetails => 'Details';

  @override
  String get galleryDelete => 'Delete from phone';

  @override
  String galleryDeleteBody(int count) {
    return '$count items will be deleted from this phone. The app does not check that the copies are still in the cloud.';
  }

  @override
  String galleryNotBackedUp(int count) {
    return '$count are not backed up: they will be lost.';
  }

  @override
  String get backedUp => 'Backed up';

  @override
  String get notBackedUp => 'Not backed up';

  @override
  String get backupBusy => 'A backup is already running';

  @override
  String get backupWaitingWifi => 'Waiting for Wi-Fi to back up';

  @override
  String get galleryActionFailed => 'The action could not be completed';

  @override
  String get photoBackup => 'Photo backup';

  @override
  String get backupHint =>
      'Uploads photos and videos from the chosen albums. Nothing is ever deleted.';

  @override
  String get backupDestination => 'Destination folder';

  @override
  String get backupNow => 'Back up now';

  @override
  String backupUploaded(int count) {
    return '$count uploaded in this run';
  }

  @override
  String get backupPermissionHint =>
      'Allow access to photos and videos to back them up';

  @override
  String get addShareLink => 'Add shared link';

  @override
  String get shareLinkHint => 'Paste the link you received';

  @override
  String get invalidShareLink => 'Not a valid share link';

  @override
  String get wrongSharePassword => 'Wrong link password';

  @override
  String shortcutCreated(Object name) {
    return 'Shortcut to “$name” created';
  }

  @override
  String get shortcut => 'Shortcut';

  @override
  String get shortcutUnsupported => 'Not available for shortcuts';

  @override
  String get autoUpdate => 'Automatic updates';

  @override
  String get restartNow => 'Restart now';

  @override
  String get updateOnClose =>
      'The update will be installed when you close the app';

  @override
  String get updateFailed => 'Couldn\'t update; download it manually';

  @override
  String get addAccount => 'Add account';

  @override
  String get transferSettings => 'Transfer settings';

  @override
  String get selectSongs => 'Select songs';

  @override
  String get playbackSpeed => 'Playback speed';

  @override
  String get pinFolder => 'Add to favorites';

  @override
  String get unpinFolder => 'Remove from favorites';

  @override
  String get pinnedFolders => 'Favorites';

  @override
  String get folderPinned => 'Added to favorites';

  @override
  String get folderUnpinned => 'Removed from favorites';

  @override
  String get jumpToDate => 'Jump to date';

  @override
  String get appLock => 'Lock the app';

  @override
  String get appLockDescription =>
      'Ask for your fingerprint or device screen lock when opening the app and when coming back after 2 minutes';

  @override
  String get appLockPrompt => 'Verify your identity to continue';

  @override
  String get unlock => 'Unlock';

  @override
  String get twoFASection => 'Two-factor authentication';

  @override
  String get enabled2FA => 'Enabled';

  @override
  String get disabled2FA => 'Disabled';

  @override
  String get enable2FA => 'Enable two-factor authentication';

  @override
  String get disable2FA => 'Disable two-factor authentication';

  @override
  String get scan2FA =>
      'Scan the code with your authenticator app (or copy the key), then enter the 6-digit code.';

  @override
  String get twoFACode => '6-digit code';

  @override
  String get passkeySection => 'Passkeys';

  @override
  String get addPasskey => 'Add new credential (on the web)';

  @override
  String get deletePasskey => 'Delete passkey';

  @override
  String passkeyCreated(String date) {
    return 'Created: $date';
  }

  @override
  String passkeyUsed(String date) {
    return 'Last used: $date';
  }

  @override
  String get passkeyNeverUsed => 'Never used';

  @override
  String get needsPasswordLogin =>
      'To change this, log in with your password or use the web.';

  @override
  String get changePassword => 'Change password';

  @override
  String get loading => 'Loading';

  @override
  String get executableNotRun =>
      'Programs aren\'t run from the app; their folder was opened';

  @override
  String get insecureSiteTitle => 'Unencrypted connection';

  @override
  String get insecureSiteWarning =>
      'This address uses http://. Others on the network could read your password and files.';
}
