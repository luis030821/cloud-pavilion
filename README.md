<div align="center">

# ☁️ CloudPavilion (云阁)

A simple client for your self-hosted **Cloudreve V4** cloud, built with Flutter.

[![license](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![platform](https://img.shields.io/badge/platform-Android%20%7C%20Linux%20%7C%20Windows%20%7C%20Web-green.svg)]()

</div>

CloudPavilion is a third-party client for Cloudreve: browse, preview, play and transfer your files.
It works with sites using standard or custom authentication headers, and you can switch between several sites and accounts.

Forked from [Miriy-been/cloud-pavilion](https://github.com/Miriy-been/cloud-pavilion).

## Goal

CloudPavilion **does not aim for 100% feature parity with Cloudreve**.
It aims to be a simple app for people who don't have the main Cloudreve interface at hand, or find it too complicated.
Administration and advanced features stay in Cloudreve.

The target is one app on every platform: Android, iOS, Linux, Windows, macOS and web.

## Features

- **Files**: list and grid views, sorting, breadcrumbs, file details
- **Batch actions**: download, share, delete, rename, move and copy
- **Favorite folders**: synced with the pinned items in the Cloudreve web sidebar
- **Categories**: images, videos, music and documents, with image and video galleries grouped by month
- **Preview**: images, video, audio, PDF, Markdown and text; video resume and playback speed
- **Search**: filter by type, optionally within the current folder
- **Drag and drop upload** (desktop and web)
- **Music player**: background playback, system media notification, loop modes, cover cache
- **Computer sync**: two-way folder sync on Linux and Windows, viewable and editable from the phone
- **Status emblems in GNOME Files** (Linux): synced, pending and error icons on synced files. Needs `nautilus-python`; run `nautilus -q` once after the first launch
- **Photo backup** (Android): automatically uploads selected albums; it never deletes
- **Transfers**: background uploads and downloads with retry
- **Trash**: restore, delete permanently, empty
- **Sharing**: create, edit and delete share links, and save links shared by others
- **Security**: password login with 2FA, fingerprint login, multiple accounts, app lock
- **Comfort**: dark and light themes, automatic cache cleanup, update check
- **Languages**: English, Español, 中文 (follows the system by default)

## Screenshots

| Files                          | Categories                        | Transfers                          |
| ------------------------------ | --------------------------------- | ---------------------------------- |
| ![Files](images/存储页.jpg)    | ![Categories](images/分类页.jpg)  | ![Transfers](images/传输页.jpg)    |

| Login                          | Profile                           | Accounts                           |
| ------------------------------ | --------------------------------- | ---------------------------------- |
| ![Login](images/登录页.jpg)    | ![Profile](images/用户页.jpg)     | ![Accounts](images/账户管理.jpg)   |

| Image preview                            | Music player                             |
| ---------------------------------------- | ---------------------------------------- |
| ![Image preview](images/图片预览效果.jpg) | ![Music player](images/音乐播放器.jpg)   |

## Platforms

| Platform                      | Status                                        |
| ----------------------------- | --------------------------------------------- |
| Android 7.0+                  | Released (APK)                                |
| Linux (needs `mpv` installed) | Released (tar.gz)                             |
| Windows                       | Released (zip)                                |
| Web                           | Released (tar.gz and Docker image)            |
| iOS, macOS                    | Project included, not built by releases yet   |

Downloads are on [GitHub Releases](https://github.com/luis030821/cloud-pavilion/releases).

## Recommended deployment

Run both web interfaces side by side, on separate subdomains:

| Address             | What it serves                      | Who uses it                     |
| ------------------- | ----------------------------------- | ------------------------------- |
| `admin.example.com` | Cloudreve V4 with its own frontend  | Administrators and power users  |
| `app.example.com`   | CloudPavilion web                   | Everyone else                   |

Both use the same accounts and files. CloudPavilion has no server of its own.

1. Deploy Cloudreve V4 and publish it at `https://admin.example.com`.
2. Run the CloudPavilion web image with [`docker/compose.yaml`](docker/compose.yaml) (port 8080) and publish it at `https://app.example.com` behind your reverse proxy. Set `API_URL=https://admin.example.com` to prefill the site address on the login screen.
3. Allow the web app's origin in Cloudreve. In `conf.ini`, then restart Cloudreve:

   ```ini
   [CORS]
   AllowOrigins = https://app.example.com
   AllowMethods = GET,POST,PUT,PATCH,DELETE,OPTIONS
   AllowHeaders = Authorization,X-Cloudreve-Token,X-Cr-Client-Id,Content-Type,Content-Length
   ExposeHeaders = ETag
   ```

4. Open `https://app.example.com` and sign in; the site address is `https://admin.example.com`.

Native apps don't need CORS: just use the Cloudreve address when signing in.
If files are stored in S3, OSS, COS or another external storage, that bucket also has to allow `https://app.example.com`.

## Development

Requirements: Flutter 3.44 (releases use 3.44.9) and a Cloudreve V4 server.

```bash
git clone https://github.com/luis030821/cloud-pavilion.git
cd cloud-pavilion
flutter pub get
flutter run
```

Build with `flutter build <apk|linux|windows|web> --release`.

Main libraries: `dio` (networking), `just_audio` and `audio_service` (music), `flutter_cache_manager` (thumbnail cache), `flutter_secure_storage` and `local_auth` (credentials and biometrics).

## Known limitations

- Only some file types can be previewed

## Disclaimer

- This is a **third-party client** for Cloudreve. It is not affiliated with or endorsed by Cloudreve.
- Some artwork, icons and sample images may come from the internet and belong to their authors. This project is for learning and exchange only, not for commercial use.
- If any material infringes your rights, contact [contacto@luisgarrido.it.com](mailto:contacto@luisgarrido.it.com) and it will be handled after verification.
- You are responsible for the data and consequences of connecting to any site. Follow that site's terms of service and your local laws.

## License

[MIT](LICENSE)
