// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get languageName => '中文';

  @override
  String get language => '语言';

  @override
  String get languageDescription => '选择 App 的显示语言';

  @override
  String get uploadSessionFailed => '创建上传会话失败';

  @override
  String get requestFailed => '请求失败';

  @override
  String get used => '已使用';

  @override
  String get storageSpace => '存储空间';

  @override
  String get usedSpace => '已用空间';

  @override
  String get totalCapacity => '总容量';

  @override
  String get freeSpace => '剩余空间';

  @override
  String updatedAt(Object time) {
    return '更新于 $time';
  }

  @override
  String get cancel => '取消';

  @override
  String get ok => '确定';

  @override
  String get sortBy => '排序方式';

  @override
  String get switchToAscending => '切换为升序';

  @override
  String get switchToDescending => '切换为降序';

  @override
  String get loadDetailsFailed => '获取详情失败';

  @override
  String get type => '类型';

  @override
  String get folder => '文件夹';

  @override
  String fileOfType(Object ext) {
    return '$ext 文件';
  }

  @override
  String get file => '文件';

  @override
  String get size => '大小';

  @override
  String get createdTime => '创建时间';

  @override
  String get modifiedTime => '修改时间';

  @override
  String get path => '路径';

  @override
  String get shareStatus => '共享状态';

  @override
  String get shared => '已分享';

  @override
  String get notShared => '未分享';

  @override
  String get uploadedBy => '上传者';

  @override
  String get storagePolicy => '存储策略';

  @override
  String get versionHistory => '历史版本';

  @override
  String get versionCurrent => '当前版本';

  @override
  String get versionActions => '版本操作';

  @override
  String get restoreVersion => '设为当前版本';

  @override
  String restoreVersionConfirm(Object time) {
    return '$time 的版本将成为该文件的当前内容。';
  }

  @override
  String get versionRestored => '已设为当前版本';

  @override
  String get deleteVersion => '删除版本';

  @override
  String deleteVersionConfirm(Object time) {
    return '$time 的版本将被永久删除，且无法恢复。';
  }

  @override
  String get versionDeleted => '版本已删除';

  @override
  String get tags => '标签';

  @override
  String get addTag => '添加标签';

  @override
  String get tagName => '标签名称';

  @override
  String removeTag(Object name) {
    return '移除标签 $name';
  }

  @override
  String get copyDirectLink => '复制直链';

  @override
  String get directLinkConfirm => '创建直链后，该文件将可被公开访问：任何拿到链接的人无需登录即可下载。';

  @override
  String get directLinkNotAllowed => '当前用户组不允许创建直链';

  @override
  String requestFailedCode(Object code) {
    return '请求失败 (code: $code)';
  }

  @override
  String get sessionExpiredToast => '登录已过期,请重新登录';

  @override
  String get systemError => '系统错误';

  @override
  String get musicPlayback => '音乐播放';

  @override
  String get appName => '云阁';

  @override
  String get remoteDownloadTask => '离线下载任务';

  @override
  String get statusQueued => '排队中';

  @override
  String get statusDownloading => '下载中';

  @override
  String get statusTransferring => '传输中';

  @override
  String get statusSeeding => '做种中';

  @override
  String get statusProcessing => '处理中';

  @override
  String get statusCompleted => '已完成';

  @override
  String get statusFailed => '失败';

  @override
  String get statusCancelled => '已取消';

  @override
  String get statusUnknown => '未知状态';

  @override
  String get unknownError => '未知错误';

  @override
  String get download => '下载';

  @override
  String get share => '分享';

  @override
  String get delete => '删除';

  @override
  String get more => '更多';

  @override
  String get moreActions => '更多操作';

  @override
  String get rename => '重命名';

  @override
  String get moveOrCopy => '移动 / 复制';

  @override
  String get details => '详情';

  @override
  String get detailsSingleOnly => '详情仅支持选择单个文件';

  @override
  String get folderDownloadUnsupported => '暂不支持下载文件夹';

  @override
  String downloadsAddedPartial(int count, int failed, Object error) {
    return '已添加 $count 个下载任务，$failed 个失败（$error）';
  }

  @override
  String downloadsAdded(int count) {
    return '已添加 $count 个下载任务';
  }

  @override
  String get deleteSelected => '批量删除';

  @override
  String trashItemsConfirm(int count) {
    return '确定将选中的 $count 项移入回收站吗？';
  }

  @override
  String get fileInUse => '文件被占用';

  @override
  String get fileInUseMessage => '部分文件正在被使用，无法删除。如果你是文件所有者，可以强制解锁后重试。';

  @override
  String deleteFailed(Object error) {
    return '删除失败：$error';
  }

  @override
  String fileCount(int count) {
    return '$count 个文件';
  }

  @override
  String sharesCreatedPartial(int count, int failed, Object error) {
    return '已创建 $count 个分享，$failed 个失败（$error），链接已复制';
  }

  @override
  String sharesCreated(int count) {
    return '已创建 $count 个分享，链接已复制';
  }

  @override
  String createShareFailed(Object error) {
    return '创建分享失败：$error';
  }

  @override
  String get copy => '复制';

  @override
  String get move => '移动';

  @override
  String get renameSingleOnly => '重命名仅支持选择单个文件';

  @override
  String get newName => '新名称';

  @override
  String renameFailed(Object error) {
    return '重命名失败：$error';
  }

  @override
  String get moveIntoSelfError => '不能将文件移动到自身或其子目录中';

  @override
  String get sameFolderError => '目标文件夹与源位置相同';

  @override
  String get passwordTooShort => '密码至少 6 位';

  @override
  String get passwordMismatch => '两次输入的密码不一致';

  @override
  String get passwordChanged => '密码修改成功，请重新登录';

  @override
  String passwordChangeFailed(Object error) {
    return '密码修改失败：$error';
  }

  @override
  String get privacySecurity => '隐私和安全';

  @override
  String get passwordSection => '密码管理';

  @override
  String get currentPassword => '当前密码';

  @override
  String get newPasswordHint => '新密码（至少 6 位）';

  @override
  String get confirmNewPassword => '确认新密码';

  @override
  String get saving => '保存中…';

  @override
  String get saveNewPassword => '保存新密码';

  @override
  String get fingerprintProtection => '指纹保护';

  @override
  String get fingerprintForSwitch => '账户切换需指纹验证';

  @override
  String get fingerprintDescription =>
      '开启后，在「账户管理」中切换账号需先通过指纹验证，防止他人直接代登本机已保存的账号';

  @override
  String get noCacheToClear => '当前没有可清理的缓存';

  @override
  String get clearCache => '清除缓存';

  @override
  String clearCacheConfirm(Object size) {
    return '将清除 $size 缓存（图片缩略图、已缓存的音乐等），清除后下次打开会自动重新加载。确定清除吗？';
  }

  @override
  String get clear => '清除';

  @override
  String cacheCleared(Object size) {
    return '已清除 $size 缓存';
  }

  @override
  String get myAccount => '我的';

  @override
  String get supportQrMessage => '如果觉得好用，欢迎扫码支持一下';

  @override
  String get thanksForSupport => '感谢支持';

  @override
  String get noNickname => '未设置昵称';

  @override
  String get appearance => '外观偏好';

  @override
  String get myShares => '我的分享';

  @override
  String get moreSettings => '更多设置';

  @override
  String get projectPage => '项目地址';

  @override
  String get downloadPath => '下载路径';

  @override
  String get checkUpdates => '检查更新';

  @override
  String get supportDeveloper => '支持开发者';

  @override
  String get appearanceDescription => '选择界面的显示模式';

  @override
  String get themeLight => '浅色';

  @override
  String get themeDark => '深色';

  @override
  String get followSystem => '跟随系统';

  @override
  String get downloadPathDescription => '选择文件下载后的保存位置';

  @override
  String get systemDownloadFolder => '系统下载目录';

  @override
  String get systemDownloadFolderDescription => '文件直接保存至系统默认 Download 文件夹';

  @override
  String get appFolder => '应用专属目录';

  @override
  String get appFolderDescription => '自动在手机根目录创建 cloudreve 文件夹存放下载文件';

  @override
  String get permissionRequired => '需要权限';

  @override
  String get allFilesPermissionMessage =>
      '保存到 /storage/emulated/0/cloudreve 需要开启「所有文件访问」权限，是否前往设置开启？';

  @override
  String get grantPermission => '去授权';

  @override
  String get logOut => '退出登录';

  @override
  String get logOutConfirm =>
      '你确认要退出登录吗？\n所有正在运行中的任务，比如上传 / 下载均会停止\n本设备上的离线文件将被删除';

  @override
  String get avatarFallback => '云';

  @override
  String get tabFiles => '存储';

  @override
  String get tabCategories => '分类';

  @override
  String get tabTransfers => '传输';

  @override
  String get tabAccount => '用户';

  @override
  String get images => '图片';

  @override
  String get videos => '视频';

  @override
  String get music => '音乐';

  @override
  String get documents => '文档';

  @override
  String get categoriesSubtitle => '按文件类型快速筛选';

  @override
  String get pullToRetry => '请下拉刷新重试';

  @override
  String loadFailed(Object error) {
    return '加载失败：$error';
  }

  @override
  String get loadMoreFailedRetry => '加载更多失败，请重试';

  @override
  String selectedCount(int count) {
    return '已选 $count 项';
  }

  @override
  String get selectAll => '全选';

  @override
  String get noFiles => '暂无文件';

  @override
  String get noFilesInCategory => '当前分类下还没有文件';

  @override
  String get allFiles => '全部文件';

  @override
  String get sortDefault => '默认排序';

  @override
  String get sortByName => '按名称';

  @override
  String get sortBySize => '按大小';

  @override
  String get sortByModified => '按修改时间';

  @override
  String get parallelUploads => '并行上传数量';

  @override
  String get parallelUploadsDescription => '同时上传的任务数（1~20），调大可加快队列进度';

  @override
  String parallelUploadsValue(int count) {
    return '$count 个';
  }

  @override
  String get save => '保存';

  @override
  String get transfersSubtitle => '下载与上传任务一览';

  @override
  String get noDownloads => '暂无下载任务';

  @override
  String get noDownloadsHint => '从「存储」页选择文件即可开始下载';

  @override
  String get noUploads => '暂无上传任务';

  @override
  String get noUploadsHint => '从「存储」页点击上传即可开始';

  @override
  String downloadFailed(Object error) {
    return '下载失败：$error';
  }

  @override
  String get pause => '暂停';

  @override
  String get resume => '继续';

  @override
  String nameConflictMessage(String name) {
    return '“$name”已存在。覆盖会上传新版本；启用版本保留时旧版本会保留。';
  }

  @override
  String nameConflictFolderMessage(String name) {
    return '“$name”已是文件夹或快捷方式，无法覆盖。';
  }

  @override
  String get replaceFile => '覆盖';

  @override
  String get keepBoth => '保留两者';

  @override
  String get skipFile => '跳过';

  @override
  String applyToAll(int count) {
    return '应用到全部 $count 个重名项';
  }

  @override
  String get uploadNameConflict => '名称已被占用或服务器上的文件已变化，点击继续选择处理方式';

  @override
  String get uploadCompleted => '上传完成';

  @override
  String uploadFailed(Object error) {
    return '上传失败：$error';
  }

  @override
  String get pausedRestart => '已暂停：继续时将重新下载';

  @override
  String pausedProgress(Object done, Object total) {
    return '已暂停 $done / $total';
  }

  @override
  String pausedAmount(Object done) {
    return '已暂停 $done';
  }

  @override
  String get paused => '已暂停';

  @override
  String get clearHistory => '清空记录';

  @override
  String get clearHistoryConfirm => '确定清空所有已完成（含失败/取消）的记录吗？进行中的任务不会被清除。';

  @override
  String get emptyAction => '清空';

  @override
  String get emptyFolder => '这里空空如也';

  @override
  String get emptyFolderHint => '上传你的第一个文件，开启云端之旅';

  @override
  String get uploadFiles => '上传文件';

  @override
  String get uploadFolder => '上传文件夹';

  @override
  String unreadableSkipped(int count) {
    return '有 $count 项无法读取，已跳过';
  }

  @override
  String get quickActions => '快速操作';

  @override
  String get newFolder => '新建文件夹';

  @override
  String get newFile => '新建文件';

  @override
  String get remoteDownload => '离线下载';

  @override
  String get myFiles => '我的存储';

  @override
  String get pleaseRetry => '请重试';

  @override
  String loadMoreFailed(Object error) {
    return '加载更多失败：$error';
  }

  @override
  String folderWithTime(Object time) {
    return '文件夹 · $time';
  }

  @override
  String get compressToZip => '压缩为 ZIP';

  @override
  String get extract => '解压';

  @override
  String extractConfirm(int count) {
    return '确定将选中的 $count 个压缩包解压到所选目录吗？';
  }

  @override
  String get extractTo => '解压到';

  @override
  String get extractHere => '解压到此';

  @override
  String extractTask(Object name) {
    return '解压 $name';
  }

  @override
  String get extractStarted => '已创建解压任务，后台处理中，完成后将通知你';

  @override
  String get downloadAsZip => '打包下载';

  @override
  String downloadAsZipConfirm(Object name) {
    return '将「$name」压缩为 zip 后自动下载到本地？';
  }

  @override
  String get zipDownloadStarted => '已创建打包任务，完成后将自动开始下载';

  @override
  String get zipFailedRetry => '打包失败，请稍后重试';

  @override
  String downloadStartedZip(Object name) {
    return '开始下载 $name.zip';
  }

  @override
  String zipDownloadFailed(Object error) {
    return '打包下载失败：$error';
  }

  @override
  String get archiveIncomplete => '服务器未返回完整的 ZIP';

  @override
  String get compressTo => '压缩到';

  @override
  String get compressHere => '压缩到此';

  @override
  String get zipName => '压缩包名称';

  @override
  String compressTask(Object name) {
    return '压缩 $name';
  }

  @override
  String compressFailed(Object error) {
    return '压缩任务创建失败：$error';
  }

  @override
  String get compressStarted => '已创建压缩任务，后台处理中，完成后将通知你';

  @override
  String get folderName => '文件夹名称';

  @override
  String createFolderFailed(Object error) {
    return '新建文件夹失败：$error';
  }

  @override
  String uploadsAdded(int count) {
    return '已添加 $count 个上传任务，可在「传输」页查看进度';
  }

  @override
  String get fileNameHint => '文件名（如：笔记.txt）';

  @override
  String get defaultFileName => '新建文件.txt';

  @override
  String createFileFailed(Object error) {
    return '新建文件失败：$error';
  }

  @override
  String itemCreated(Object name) {
    return '已创建「$name」';
  }

  @override
  String get searchFiles => '搜索文件名';

  @override
  String get searchPrompt => '输入关键词搜索文件';

  @override
  String get searchPromptHint => '支持搜索当前站点下的所有文件';

  @override
  String get recentSearches => '最近搜索';

  @override
  String get noSearchResults => '未找到匹配的文件';

  @override
  String get noSearchResultsHint => '换个关键词试试';

  @override
  String linkCopied(Object url) {
    return '链接已复制：$url';
  }

  @override
  String get deleteShare => '删除分享';

  @override
  String deleteShareConfirm(Object name) {
    return '确定删除「$name」的分享链接吗？';
  }

  @override
  String get shareDeleted => '已删除分享链接';

  @override
  String get shareExpired => '已过期';

  @override
  String get shareNoExpiry => '永久有效';

  @override
  String shareExpiresOn(Object year, Object month, Object day) {
    return '至 $year-$month-$day';
  }

  @override
  String downloadsRemaining(int count) {
    return '剩余 $count 次';
  }

  @override
  String downloadsMade(int count) {
    return '已下载 $count 次';
  }

  @override
  String get editShare => '编辑分享';

  @override
  String get accessPasswordReadOnly => '访问密码不可修改';

  @override
  String get expiry => '有效期';

  @override
  String get expiryNever => '永久';

  @override
  String get expiryOneDay => '1 天';

  @override
  String get expirySevenDays => '7 天';

  @override
  String get expiryThirtyDays => '30 天';

  @override
  String get expireAfterDownloads => '下载后自动过期';

  @override
  String get downloadLimit => '下载次数';

  @override
  String get downloadLimitHint => '达到次数后失效';

  @override
  String loadShareFailed(Object error) {
    return '获取分享信息失败：$error';
  }

  @override
  String get shareUnavailable => '该分享已过期或源文件不可用，请删除后重新创建';

  @override
  String get shareSourceMissing => '无法获取分享源文件，编辑失败';

  @override
  String get shareUpdated => '分享设置已更新';

  @override
  String editFailed(Object error) {
    return '编辑失败：$error';
  }

  @override
  String get allShares => '全部分享';

  @override
  String get sortByTime => '按时间';

  @override
  String get sortByViews => '按访问量';

  @override
  String get sortByExpired => '按是否过期';

  @override
  String get noShares => '暂无分享';

  @override
  String get noSharesHint => '在「存储」页长按文件即可创建分享链接';

  @override
  String visitCount(int count) {
    return '访问 $count 次';
  }

  @override
  String get copyLink => '复制链接';

  @override
  String restoreFailed(Object error) {
    return '恢复失败：$error';
  }

  @override
  String itemRestored(Object name) {
    return '已恢复「$name」';
  }

  @override
  String get deleteForever => '彻底删除';

  @override
  String deleteForeverConfirm(Object name) {
    return '确定永久删除「$name」吗？此操作不可恢复';
  }

  @override
  String itemDeletedForever(Object name) {
    return '已永久删除「$name」';
  }

  @override
  String get emptyTrash => '清空回收站';

  @override
  String emptyTrashConfirm(int count) {
    return '确定永久删除回收站中的全部 $count 项吗？此操作不可恢复';
  }

  @override
  String get trashEmptied => '已清空回收站';

  @override
  String get trash => '回收站';

  @override
  String get sortByDeleted => '按删除时间';

  @override
  String get trashIsEmpty => '回收站为空';

  @override
  String get trashIsEmptyHint => '删除的文件会先进入这里，30 天后自动清除';

  @override
  String get offlineTitle => '离线文件';

  @override
  String get offlineKeep => '离线可用';

  @override
  String get offlineRemove => '删除离线副本';

  @override
  String get offlineDownloading => '正在下载以供离线使用…';

  @override
  String get offlineReady => '已可离线使用';

  @override
  String get offlinePending => '暂未下载成功，稍后会重试';

  @override
  String get offlineFoldersIgnored => '文件夹无法离线保存，仅支持文件';

  @override
  String get offlineKeptEdits => '有尚未上传的修改，上传完成前保留本地副本';

  @override
  String get offlineEmpty => '还没有离线文件';

  @override
  String get offlineEmptyHint => '在文件菜单中选择「离线可用」，断网时也能打开';

  @override
  String get offlineNotDownloaded => '尚未下载';

  @override
  String get offlineGone => '云端已不存在';

  @override
  String get offlineCannotOpen => '此设备无法离线打开这种文件';

  @override
  String get logIn => '登录';

  @override
  String get serverAddress => '站点地址';

  @override
  String get email => '邮箱';

  @override
  String get emailHint => '用户邮箱';

  @override
  String get password => '密码';

  @override
  String get passwordHint => '登录密码';

  @override
  String get showPassword => '显示密码';

  @override
  String get hidePassword => '隐藏密码';

  @override
  String movedToTrash(int count) {
    return '已将 $count 项移到回收站';
  }

  @override
  String get view => '查看';

  @override
  String get restore => '恢复';

  @override
  String itemsRestored(int count) {
    return '已恢复 $count 项';
  }

  @override
  String itemsDeletedForever(int count) {
    return '已永久删除 $count 项';
  }

  @override
  String deleteForeverManyConfirm(int count) {
    return '确定永久删除 $count 项？此操作无法撤销';
  }

  @override
  String get manageAccounts => '多账号管理';

  @override
  String get logInWithBrowser => '使用通行密钥登录（浏览器）';

  @override
  String get browserLoginDone => '已完成，请返回应用。';

  @override
  String get emailRequired => '邮箱不能为空';

  @override
  String get passwordRequired => '密码不能为空';

  @override
  String get forgotPassword => '忘记密码？';

  @override
  String get createAccount => '注册账号';

  @override
  String get registerDisabled => '该站点未开放注册';

  @override
  String get accountCreated => '注册成功，现在可以登录了';

  @override
  String get activationEmailSent => '我们已发送激活邮件，请查收';

  @override
  String get emailInUse => '该邮箱已被注册';

  @override
  String get resetEmailSent => '我们已发送密码重置邮件，请查收';

  @override
  String get passwordConfirm => '确认密码';

  @override
  String get searchContent => '搜索内容';

  @override
  String get openInOffice => '用 Office 打开';

  @override
  String get officeUnavailable => '站点的在线编辑器无法打开此文件';

  @override
  String get captchaHint => '图中的验证码';

  @override
  String get captchaRequired => '请输入图中的字符';

  @override
  String get captchaImageLabel => '图形验证码，点击换一张';

  @override
  String get captchaLoadFailed => '图片加载失败。';

  @override
  String get captchaUnsupported => '该站点使用了本应用不支持的验证码类型';

  @override
  String get twoFactorTitle => '两步验证';

  @override
  String get twoFactorHint => '6 位验证码';

  @override
  String get twoFactorWrongCode => '验证码错误，请重试';

  @override
  String get wrongCredentials => '邮箱或密码错误';

  @override
  String get invalidInput => '输入有误';

  @override
  String requestFailedStatus(Object status) {
    return '请求失败 ($status)';
  }

  @override
  String get connectTimeout => '连接超时，请检查网络';

  @override
  String get responseTimeout => '响应超时，请稍后重试';

  @override
  String get connectionFailedCheckServer => '网络连接失败，请检查站点地址与网络';

  @override
  String get networkRequestFailed => '网络请求失败，请重试';

  @override
  String operationFailed(Object error) {
    return '操作失败：$error';
  }

  @override
  String get serverConfigError => '站点配置错误';

  @override
  String get accountManagement => '账户管理';

  @override
  String get noAccounts => '还没有绑定任何账号';

  @override
  String get noAccountsHint => '点击右上角 + 绑定新站点';

  @override
  String get deleteAccount => '删除账号';

  @override
  String deleteAccountConfirm(Object name) {
    return '确定移除「$name」的本地登录记录吗？\n删除后再次登录需重新输入密码。';
  }

  @override
  String get accountDeleted => '已删除账号';

  @override
  String get accountMissingCredentials => '该账号缺少登录信息，请重新登录';

  @override
  String get fingerprintSwitchPrompt => '验证指纹后切换账号';

  @override
  String trashSongsConfirm(int count) {
    return '确定将选中的 $count 首歌曲移入回收站吗？';
  }

  @override
  String itemsDeleted(int count) {
    return '已删除 $count 项';
  }

  @override
  String get nothingPlaying => '暂无播放内容';

  @override
  String get nothingPlayingHint => '去「存储」页选择一首音乐开始播放';

  @override
  String get musicPlayer => '音乐播放器';

  @override
  String get retry => '重试';

  @override
  String get repeatAll => '列表循环';

  @override
  String get repeatOne => '单曲循环';

  @override
  String get playInOrder => '顺序播放';

  @override
  String get playlist => '播放列表';

  @override
  String get longPressMultiSelect => '长按可多选';

  @override
  String get saved => '已保存';

  @override
  String saveFailed(Object error) {
    return '保存失败：$error';
  }

  @override
  String downloadStarted(Object name) {
    return '开始下载 $name';
  }

  @override
  String shareLinkCopied(Object url) {
    return '分享链接已复制：$url';
  }

  @override
  String trashItemConfirm(Object name) {
    return '确定将「$name」移入回收站吗？';
  }

  @override
  String get fontSize => '字号';

  @override
  String get lineSpacing => '行距';

  @override
  String get spacingCompact => '紧凑';

  @override
  String get spacingNormal => '标准';

  @override
  String get spacingWide => '宽松';

  @override
  String get renamed => '已重命名';

  @override
  String get enterNewName => '输入新名称';

  @override
  String get previewUnsupported => '该文件将使用设备上的其他应用打开，保存的修改会在返回此处时上传到云端';

  @override
  String get openWithApp => '用其他应用打开';

  @override
  String get openFailed => '无法打开，请检查网络以及是否已安装支持该类型的应用';

  @override
  String get textLoadFailed => '文本加载失败';

  @override
  String get enterContent => '输入内容…';

  @override
  String get edit => '编辑';

  @override
  String get moveTo => '移动到';

  @override
  String get moveHere => '移动到此';

  @override
  String get noSubfolders => '该文件夹下没有子文件夹';

  @override
  String get copyTo => '复制到';

  @override
  String get parentFolder => '上一级';

  @override
  String get copyHere => '复制到此';

  @override
  String get loadFailedPullToRetry => '加载失败，请下拉刷新重试';

  @override
  String get cancelDownload => '取消下载';

  @override
  String cancelRemoteDownloadConfirm(Object name) {
    return '确定取消「$name」的离线下载吗？';
  }

  @override
  String itemCancelled(Object name) {
    return '已取消「$name」';
  }

  @override
  String get tryAgainLater => '请稍后重试';

  @override
  String cancelFailed(Object error) {
    return '取消失败：$error';
  }

  @override
  String get noRemoteDownloads => '暂无离线下载任务';

  @override
  String get noRemoteDownloadsHint => '点击右上角「新建」按钮，粘贴链接即可下载到云盘';

  @override
  String get inProgress => '进行中';

  @override
  String completedSize(Object size) {
    return '已完成 · $size';
  }

  @override
  String failedReason(Object reason) {
    return '失败：$reason';
  }

  @override
  String get downloadTo => '下载到';

  @override
  String get chooseThisFolder => '选择此目录';

  @override
  String get enterAtLeastOneLink => '请输入至少一个下载链接';

  @override
  String remoteDownloadsAdded(int count) {
    return '已添加 $count 个离线下载任务，后台处理中，完成后将通知你';
  }

  @override
  String get remoteDownloadStarted => '已创建离线下载任务，后台处理中，完成后将通知你';

  @override
  String remoteDownloadName(Object name) {
    return '离线下载「$name」';
  }

  @override
  String createFailed(Object error) {
    return '创建失败：$error';
  }

  @override
  String get newRemoteDownload => '新建离线下载';

  @override
  String get remoteDownloadDescription => '服务器后台下载链接到云盘，支持 http / 磁力 / BT 等';

  @override
  String get downloadLinks => '下载链接';

  @override
  String get downloadLinksHint => '输入下载链接，每行一个';

  @override
  String get change => '更换';

  @override
  String get create => '创建';

  @override
  String get createShare => '创建分享';

  @override
  String get accessPassword => '访问密码';

  @override
  String get accessPasswordHint => '留空为公开分享';

  @override
  String get playbackFailed => '播放失败，请检查网络后重试';

  @override
  String get audioLoadFailed => '音频加载失败，请检查网络后重试';

  @override
  String get notLoggedIn => '未登录';

  @override
  String get refreshTokenMissing => 'refresh token 不存在';

  @override
  String get refreshTokenFailed => '刷新 token 失败';

  @override
  String downloadInterruptedProgress(Object size) {
    return '下载中断（已下载 $size MB，可继续）';
  }

  @override
  String get downloadInterrupted => '下载已中断';

  @override
  String get allFilesPermissionNeeded =>
      '需要开启「所有文件访问」权限才能保存到 /storage/emulated/0/cloudreve';

  @override
  String get cannotCreateAppFolder => '无法创建下载目录 /storage/emulated/0/cloudreve';

  @override
  String itemDownloadFailed(Object name, Object error) {
    return '下载「$name」失败：$error';
  }

  @override
  String get cannotCreateDownloadFolder => '无法创建下载目录';

  @override
  String get networkError => '网络错误';

  @override
  String get saveFileFailed => '保存文件失败';

  @override
  String get saveToSystemFolderFailed => '保存到系统下载目录失败';

  @override
  String get sessionExpired => '登录已过期，请重新登录';

  @override
  String get networkTimeout => '网络超时';

  @override
  String get certificateFailed => '证书校验失败';

  @override
  String get invalidServerResponse => '服务器响应异常';

  @override
  String get connectionFailed => '网络连接失败';

  @override
  String get fileAlreadyExists => '目标位置已存在同名文件';

  @override
  String alreadyLatestVersion(Object version) {
    return '当前已是最新版本 v$version';
  }

  @override
  String get checkUpdatesFailed => '检查更新失败，请稍后再试';

  @override
  String newVersionFound(Object version) {
    return '发现新版本 v$version';
  }

  @override
  String currentVersion(Object version) {
    return '当前版本 v$version';
  }

  @override
  String get remindLater => '稍后提醒';

  @override
  String get updateNow => '立即更新';

  @override
  String uploadInterruptedProgress(Object size) {
    return '上传中断（已传 $size MB，可重试继续）';
  }

  @override
  String get uploadInterrupted => '上传已中断';

  @override
  String uploadErrorProgress(Object error, Object sent, Object total) {
    return '$error（已传 $sent/$total MB，可重试继续）';
  }

  @override
  String itemUploadFailed(Object name, Object error) {
    return '上传「$name」失败：$error';
  }

  @override
  String get backgroundTask => '后台任务';

  @override
  String taskCompleted(Object name) {
    return '$name 已完成';
  }

  @override
  String taskStatusUnknown(Object name) {
    return '$name 状态未知，请稍后查看';
  }

  @override
  String taskFailed(Object name) {
    return '$name 失败';
  }

  @override
  String copyFailed(Object error) {
    return '复制失败：$error';
  }

  @override
  String moveFailed(Object error) {
    return '移动失败：$error';
  }

  @override
  String itemsCopied(int count) {
    return '已复制 $count 项';
  }

  @override
  String itemsMoved(int count) {
    return '已移动 $count 项';
  }

  @override
  String get tabDownloads => '下载';

  @override
  String get tabUploads => '上传';

  @override
  String get tabComputer => '电脑';

  @override
  String get computerEmpty => '暂无同步文件夹';

  @override
  String get computerEmptyHint => '在 Linux 或 Windows 客户端选择文件夹后会显示在这里';

  @override
  String get syncFolders => '同步文件夹';

  @override
  String get syncFoldersHint => '这些文件夹中的更改会与 Cloudreve 双向同步，通常在一分钟左右生效。';

  @override
  String get advancedOptions => '高级选项';

  @override
  String get autostart => '开机启动';

  @override
  String get autostartHint => '登录系统后自动打开应用';

  @override
  String get startHidden => '隐藏启动';

  @override
  String get startHiddenHint => '开机启动时不显示窗口';

  @override
  String get quit => '退出';

  @override
  String get keepRunning => '后台运行';

  @override
  String get keepRunningHint => '关闭窗口后应用继续运行并同步，可通过系统托盘图标重新显示或完全退出';

  @override
  String editsUploaded(Object name) {
    return '「$name」的修改已保存到云端';
  }

  @override
  String editsUploadFailed(Object name) {
    return '「$name」的修改上传失败，稍后将重试';
  }

  @override
  String get syncAddFolder => '添加文件夹';

  @override
  String get syncNow => '立即同步';

  @override
  String get syncPending => '等待同步';

  @override
  String get syncChecking => '正在检查更改…';

  @override
  String syncProgress(int done, int total) {
    return '正在同步 $done/$total';
  }

  @override
  String syncUpToDate(String time) {
    return '已同步于 $time';
  }

  @override
  String get syncStop => '停止同步';

  @override
  String syncStopConfirm(String path) {
    return '“$path” 将停止同步，本机与 Cloudreve 中的文件都会保留。';
  }

  @override
  String syncAddFailed(String error) {
    return '无法添加文件夹：$error';
  }

  @override
  String get syncRootNotAllowed => '不能同步整个磁盘';

  @override
  String syncFolderOverlap(String path) {
    return '与已同步的文件夹重叠：$path';
  }

  @override
  String get syncFolderUnavailable => '文件夹不可用或已被替换；如确认无误，请移除后重新添加';

  @override
  String get syncChangedMeanwhile => '同步期间发生变化，稍后重试';

  @override
  String get syncTypeClash => '存在同名的文件与文件夹';

  @override
  String get syncConflictTag => '冲突';

  @override
  String get syncExclude => '排除项';

  @override
  String get syncExcludeHint => '用逗号分隔的名称';

  @override
  String get syncExcludeInvalid => '只能填写名称，不能包含 / 或 \\';

  @override
  String syncPaused(int count) {
    return '已暂停：本次同步将删除 $count 个文件';
  }

  @override
  String get syncDeleteFiles => '删除文件';

  @override
  String syncDeleteConfirm(int count, Object path) {
    return '“$path”中的 $count 个文件将从本机或 Cloudreve 删除，请确认这是你想要的。';
  }

  @override
  String get open => '打开';

  @override
  String get newItem => '新建';

  @override
  String get refresh => '刷新';

  @override
  String get changeView => '切换视图';

  @override
  String get columnName => '名称';

  @override
  String get detailsHint => '选择一个文件以查看详情';

  @override
  String storageUsage(String used, String total) {
    return '$used / $total';
  }

  @override
  String get previousFile => '上一个';

  @override
  String get nextFile => '下一个';

  @override
  String get waitingWifi => '等待 WiFi';

  @override
  String get wifiOnly => '仅 WiFi 传输';

  @override
  String get uploadTo => '上传到';

  @override
  String get uploadHere => '上传到这里';

  @override
  String get filterAll => '全部';

  @override
  String get searchInFolder => '仅当前文件夹';

  @override
  String dropToUpload(String folder) {
    return '松开即可上传到 $folder';
  }

  @override
  String get dropFoldersSkipped => '暂不支持拖入文件夹';

  @override
  String get tabGallery => '相册';

  @override
  String get backupOff => '备份未开启，点按设置';

  @override
  String backupOn(int count, String folder) {
    return '备份已开启 · $count 个相册 → $folder';
  }

  @override
  String get galleryEmpty => '没有照片或视频';

  @override
  String get backupForegroundOnly => 'iOS 上仅在应用打开时备份。';

  @override
  String get galleryDesc => '本机照片和视频';

  @override
  String get galleryView => '视图';

  @override
  String get viewDay => '日';

  @override
  String get viewCompact => '日（紧凑）';

  @override
  String get viewMonth => '月';

  @override
  String get viewYear => '年';

  @override
  String get galleryAdvanced => '高级';

  @override
  String get galleryInNav => '在导航栏中显示';

  @override
  String gallerySelected(int count) {
    return '已选 $count 项';
  }

  @override
  String get galleryShare => '分享';

  @override
  String get galleryDetails => '详情';

  @override
  String get galleryDelete => '从手机删除';

  @override
  String galleryDeleteBody(int count) {
    return '将从本机删除 $count 项。应用不会核对云端副本是否仍然存在。';
  }

  @override
  String galleryNotBackedUp(int count) {
    return '其中 $count 项未备份，删除后将丢失。';
  }

  @override
  String get backedUp => '已备份';

  @override
  String get notBackedUp => '未备份';

  @override
  String get backupBusy => '备份正在进行中';

  @override
  String get backupWaitingWifi => '等待 WiFi 后备份';

  @override
  String get galleryActionFailed => '操作失败';

  @override
  String get photoBackup => '照片备份';

  @override
  String get backupHint => '上传所选相册中的照片和视频，从不删除任何内容。';

  @override
  String get backupDestination => '目标文件夹';

  @override
  String get backupNow => '立即备份';

  @override
  String backupUploaded(int count) {
    return '本次已上传 $count 个';
  }

  @override
  String get backupPermissionHint => '请允许访问照片和视频以进行备份';

  @override
  String get addShareLink => '添加分享链接';

  @override
  String get shareLinkHint => '粘贴收到的分享链接';

  @override
  String get invalidShareLink => '不是有效的分享链接';

  @override
  String get wrongSharePassword => '分享密码错误';

  @override
  String shortcutCreated(Object name) {
    return '已创建“$name”的快捷方式';
  }

  @override
  String get shortcut => '快捷方式';

  @override
  String get shortcutUnsupported => '快捷方式不支持此操作';

  @override
  String get autoUpdate => '自动更新';

  @override
  String get restartNow => '立即重启';

  @override
  String get updateOnClose => '更新将在退出应用后安装';

  @override
  String get updateFailed => '更新失败，请手动下载';

  @override
  String get addAccount => '添加账号';

  @override
  String get transferSettings => '传输设置';

  @override
  String get selectSongs => '选择歌曲';

  @override
  String get playbackSpeed => '播放速度';

  @override
  String get pinFolder => '添加到收藏';

  @override
  String get unpinFolder => '取消收藏';

  @override
  String get pinnedFolders => '收藏';

  @override
  String get folderPinned => '已添加到收藏';

  @override
  String get folderUnpinned => '已取消收藏';

  @override
  String get jumpToDate => '跳转到日期';

  @override
  String get appLock => '应用锁';

  @override
  String get appLockDescription => '打开应用时，以及离开超过 2 分钟后返回时，需验证指纹或设备锁屏密码';

  @override
  String get appLockPrompt => '验证身份以继续';

  @override
  String get unlock => '解锁';

  @override
  String get twoFASection => '两步验证';

  @override
  String get enabled2FA => '已启用';

  @override
  String get disabled2FA => '未启用';

  @override
  String get enable2FA => '启用两步验证';

  @override
  String get disable2FA => '关闭两步验证';

  @override
  String get scan2FA => '用身份验证器扫描二维码（或复制密钥），然后输入 6 位验证码。';

  @override
  String get twoFACode => '6 位验证码';

  @override
  String get passkeySection => '通行密钥';

  @override
  String get addPasskey => '添加新凭证（网页端）';

  @override
  String get deletePasskey => '删除通行密钥';

  @override
  String passkeyCreated(String date) {
    return '创建于 $date';
  }

  @override
  String passkeyUsed(String date) {
    return '最近使用 $date';
  }

  @override
  String get passkeyNeverUsed => '从未使用';

  @override
  String get needsPasswordLogin => '请使用密码登录或在网页端修改。';

  @override
  String get changePassword => '修改密码';

  @override
  String get loading => '加载中';

  @override
  String get executableNotRun => '应用内不运行程序，已打开所在文件夹';

  @override
  String get insecureSiteTitle => '未加密的连接';

  @override
  String get insecureSiteWarning => '此地址使用 http://，网络中的他人可能读取你的密码和文件。';
}
