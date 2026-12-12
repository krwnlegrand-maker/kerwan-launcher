# KERWAN Launcher — GTA VI sur PC

🇫🇷 Français · [🇬🇧 English](#english)

[![Discord](https://img.shields.io/badge/Discord-Rejoindre%20le%20serveur-5865F2?logo=discord&logoColor=white)](https://discord.gg/uJStt9wX8)

Launcher Windows gratuit et open source pour lancer les ports PC de GTA VI **en un clic**.
Il installe le bon moteur selon ta carte graphique, configure tout, puis tu cliques sur **JOUER**.

![Accueil](captures/accueil.png)

## Fonctionnalités

- **Le bon moteur automatiquement** : [Vodka](https://github.com/skuza-oss/vodka) pour les cartes **NVIDIA**, [LARP V3](https://github.com/larpcity/larp) pour les cartes **AMD**. Téléchargés depuis leurs sources officielles, avec vérification SHA256.
- **3 étapes** : installer le launcher → choisir son dossier de jeu → **JOUER**.
- **Réparation automatique** : si un moteur manque ou est cassé, le launcher propose de le réinstaller (et installe le runtime Visual C++ signé Microsoft s'il manque).
- **Importer ma sauvegarde** : le launcher trouve tout seul tes parties sur le PC ; tu choisis, tu cliques sur Importer. L'ancienne sauvegarde est toujours gardée.
- **Ajouter un mod** (ex. Menyoo) en un clic.
- **+ Ajouter** : ajoute ta propre version du jeu (dépôt GitHub, dossier ou .exe).
- **Performance** : profils, limite de FPS, DLSS, boost GPU/CPU, moniteur en direct, manette.
- **KERWAN CORE (optionnel)** : assistant IA **local** (Ollama, rien n'est envoyé en ligne) pour diagnostiquer et réparer. Bouton « Télécharger l'IA » ; l'IA est fermée automatiquement quand tu lances le jeu pour libérer la carte graphique.

![KERWAN CORE](captures/kerwan-core.png)

## Important

- **Aucun fichier du jeu n'est inclus.** Tu dois utiliser ta propre copie du jeu.
- Projet communautaire **non officiel**, sans lien avec Rockstar Games ou Take-Two Interactive.
- Les moteurs Vodka et LARP appartiennent à leurs auteurs et gardent leurs propres licences : le launcher ne fait que les télécharger depuis leurs dépôts officiels.
- Les mod menus sont réservés au solo et à tes propres serveurs.

## Configuration

- Windows 10 / 11 64 bits
- Carte graphique NVIDIA (Vodka) ou AMD (LARP V3)
- Connexion Internet pour la première installation
- IA optionnelle : environ 5 Go d'espace

## Compiler depuis les sources

1. Installer [Inno Setup 6](https://jrsoftware.org/isinfo.php) et le module ps2exe : `Install-Module ps2exe -Scope CurrentUser`
2. Lancer `compiler.ps1` (PowerShell) : il crée `KERWAN-Launcher-Setup.exe` à la racine du dossier.

| Dossier | Contenu |
|---|---|
| `launcher/` | Le launcher (PowerShell + WPF) |
| `installation/` | Installation et réparation des moteurs, modèles de lancement |
| `installateur/` | Script Inno Setup de l'installateur |
| `outils/` | Génération de l'image de fond par défaut (image originale) |

## Aide et communauté

Questions, bugs, mises à jour : rejoins le Discord 👉 **https://discord.gg/uJStt9wX8**

## Licence

[MIT](LICENSE) © KERWAN

---

<a name="english"></a>
## 🇬🇧 English

Free, open-source Windows launcher to run the GTA VI PC ports **in one click**.

- Installs the right engine for your GPU: **Vodka** for **NVIDIA**, **LARP V3** for **AMD**, downloaded from their official sources with SHA256 checks.
- Install the launcher → pick your game folder → **PLAY**.
- Automatic repair, one-click **save import** (finds your saves automatically), **mod install** (e.g. Menyoo), custom versions, performance tools.
- Optional **local** AI assistant (Ollama, nothing sent online), closed automatically when the game starts.

**No game files are included** — you need your own copy of the game. Unofficial community project, not affiliated with Rockstar Games or Take-Two Interactive. Vodka and LARP belong to their authors under their own licenses.

Help, bug reports and updates on Discord: **https://discord.gg/uJStt9wX8**

Build: install Inno Setup 6 and `ps2exe`, then run `compiler.ps1`. License: MIT.
