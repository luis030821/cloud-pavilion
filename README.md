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
- **Search**: filter by type, optionally within the current folder; if the server enables it, full-text search over file contents with matched snippets
- **Drag and drop upload** (desktop and web)
- **Music player**: background playback, system media notification, loop modes, cover cache
- **Computer sync**: two-way folder sync on Linux and Windows, viewable and editable from the phone
- **Status emblems in GNOME Files** (Linux): synced, pending and error icons on synced files. Needs `nautilus-python`; run `nautilus -q` once after the first launch
- **Photo backup** (Android): automatically uploads selected albums; it never deletes
- **Transfers**: background uploads and downloads with retry
- **Trash**: restore, delete permanently, empty
- **Sharing**: create, edit and delete share links, and save links shared by others
- **Security**: password login with 2FA, fingerprint login, multiple accounts, app lock
- **Account**: create a new account and request a password reset email from the login screen (image captcha included)
- **Office editing** (web): open documents and spreadsheets with the server's WOPI editor (Collabora, Office Online…) in a new browser tab
- **Comfort**: dark and light themes, automatic cache cleanup, update check
- **Languages**: English, Español, 中文 (follows the system by default)

## Screenshots

### Desktop and web

| Files | Grid view |
| ----- | --------- |
| ![Files](images/screenshots/files.png) | ![Grid view](images/screenshots/grid.png) |

| Image preview | Music player |
| ------------- | ------------ |
| ![Image preview](images/screenshots/preview.png) | ![Music player](images/screenshots/music.png) |

| Image category | Account |
| -------------- | ------- |
| ![Image category](images/screenshots/gallery.png) | ![Account](images/screenshots/profile.png) |

| Login |
| ----- |
| ![Login](images/screenshots/login.png) |

### Mobile layout

| Files | Categories | Account |
| ----- | ---------- | ------- |
| ![Files on a phone](images/screenshots/mobile-files.png) | ![Categories on a phone](images/screenshots/mobile-categories.png) | ![Account on a phone](images/screenshots/mobile-account.png) |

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

Run both web interfaces side by side, on separate subdomains. The main address goes to CloudPavilion, the simple, easy to use, multiplatform one; the full, more complex Cloudreve interface stays as the admin panel:

| Address             | What it serves                      | Who uses it                     |
| ------------------- | ----------------------------------- | ------------------------------- |
| `admin.drive.example.com` | Cloudreve V4 with its own frontend  | Administrators and power users  |
| `drive.example.com`   | CloudPavilion web                   | Everyone else                   |

Both use the same accounts and files. CloudPavilion has no server of its own.

1. [`docker/compose.yaml`](docker/compose.yaml) runs everything: Cloudreve (port 5212), PostgreSQL, Redis and CloudPavilion web (port 8080). Create the `.env` file described at the top of it and run `docker compose up -d`.
2. In your reverse proxy, publish port 5212 as `https://admin.drive.example.com` and port 8080 as `https://drive.example.com`.
3. The compose file already allows the web app's origin. If you run Cloudreve another way, set it in `conf.ini` and restart:

   ```ini
   [CORS]
   AllowOrigins = https://drive.example.com
   AllowMethods = GET,POST,PUT,PATCH,DELETE,OPTIONS
   AllowHeaders = Authorization,X-Cloudreve-Token,X-Cr-Client-Id,Content-Type,Content-Length
   ExposeHeaders = ETag
   ```

4. Open `https://drive.example.com` and sign in; the site address is `https://admin.drive.example.com`.

Native apps don't need CORS: just use the Cloudreve address when signing in.
If files are stored in S3, OSS, COS or another external storage, that bucket also has to allow `https://drive.example.com`.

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
