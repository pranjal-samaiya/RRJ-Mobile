# RRJ Showroom 0.1

Personal, offline Flutter quotation prototype adapted from [Mini POS + Inventory](https://github.com/AmrNabil12/Mini-POS-Inventory-Flutter/tree/281ecfccff5e47c48a03ab775203a3caeb5b2c96) under MIT. See LICENSE. Reuses the cart item, money calculator, calculation tests and platform scaffolding. RRJ has a new interface and local Hive storage. No accounts or server.

Choose a sample design, enter today's rupees per gram for its metal, adjust grams and percentage making charge, then add it to the quote. Tap Quote to change quantity, copy the estimate, or save. Saved estimates keep their original rates. Metal value is rounded to paise before adding rounded percentage making charges. No tax, stones, discounts, stock management or payments. Use test data. No backups or editing of saved designs in this version.

## Phone exchange

In a native build, open the QR action on two trusted phones on the same Wi-Fi. Show on one and scan on the other. The code grants access to all sample and added designs, photos and saved estimates for this exchange. Keep it private. Each direction transfers a complete snapshot up to 24 MB. Rates and carts stay local. Conflicting IDs stop import locally. Retry interrupted transfers with a new code. There is no permanent pairing or automatic sync. Test with non-sensitive data until physical-device verification.

## Build

Run flutter pub get, flutter analyze and flutter test. Use flutter run on a configured Android or iOS device with the appropriate SDK and signing. The Mac preview uses a local Electron custom scheme without a server. It excludes QR exchange. To rebuild on this Mac use flutter build web --no-web-resources-cdn --pwa-strategy=none and bash desktop/package.sh with the extracted Electron runtime in desktop/runtime. Data belongs to the local app profile. Keep it installed to retain your test data.
