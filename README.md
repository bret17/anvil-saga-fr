# ⚒️ Anvil Saga — Traduction Française Intégrale (100 %)

![Progression](https://img.shields.io/badge/Traduction-100%25%20(9%20815%20lignes)-brightgreen)
![Plateforme](https://img.shields.io/badge/Plateforme-Windows%2010%20%2F%2011-blue)
![Dépendances](https://img.shields.io/badge/Dépendances-Aucune%20(sans%20Python)-informational)
![Version](https://img.shields.io/badge/Version-1.0-orange)

Patch de traduction **100 % en français** pour le jeu de gestion médiéval **Anvil Saga** (Steam / PC), avec un installateur automatique en 2 clics ne nécessitant aucun logiciel tiers.

---

## ✨ Contenu de la traduction

Les **9 815 lignes** du jeu sont intégralement traduites en français, avec un glossaire cohérent (termes de forge, personnages, factions, tutoiement/vouvoiement adapté et clins d'œil humoristiques conservés) et un support natif complet des accents français dans la police pixel-art du jeu (`AlphaPixels`) :

- ✅ **Menus, options et interface (HUD)** : construction, gestion de l'atelier, ouvriers, infobulles, modificateurs d'événements, succès.
- ✅ **Tutoriel complet de la foire** et prologue.
- ✅ **Histoire principale complète** : Chapitres 1, 2 et 3, toutes les fins et les foires.
- ✅ **Toutes les quêtes secondaires, commandes spéciales et événements narratifs**.
- ✅ **Tous les dialogues et bulles des PNJ**.
- ✅ **Tous les objets, armes, outils, meubles, décorations, livres et traits**.

> **Propre et légal** : ce dépôt et l'archive `.zip` ne contiennent **aucun fichier du jeu original**. L'installateur patche directement votre propre copie d'*Anvil Saga* en créant une sauvegarde automatique.

---

## 📥 Tutoriel d'installation (Windows 10 / 11)

Aucun outil supplémentaire (ni Python, ni UABE) n'est requis.

1. Rendez-vous dans l'onglet [**Releases**](../../releases) et téléchargez **`Anvil_Saga_Patch_FR.zip`**.
2. **Décompressez** l'archive complète dans un dossier de votre choix (par exemple sur votre Bureau).
3. Vérifiez qu'**Anvil Saga est fermé**.
4. Double-cliquez sur **`Installer_Traduction_FR.bat`**.
   - L'installateur détecte automatiquement votre dossier Steam *Anvil Saga* (sur n'importe quel disque `C:`, `D:`, `E:`…).
   - Si le jeu est installé dans un dossier personnalisé, une fenêtre Windows s'ouvre pour vous permettre de le sélectionner.
   - Une sauvegarde intacte (`Anvil Saga_Data\resources.assets.bak`) est créée automatiquement avant toute modification.

### 🇫🇷 Activer le français dans le jeu

1. Lancez **Anvil Saga**.
2. Ouvrez **Settings** → **Language**.
3. Sélectionnez la **2ᵉ langue : `Русский`**.
4. Si les menus ne changent pas immédiatement, fermez et relancez le jeu.

> **Pourquoi faut-il choisir « Русский » ?**
> Le moteur du jeu utilise en interne la 1re colonne (*English*) comme identifiant pour relier les portraits des personnages aux dialogues. En remplaçant le 2ᵉ créneau de langue (qui partage exactement la même police pixel-art `AlphaPixels` avec tous les accents français), **100 % des portraits, noms et dialogues fonctionnent sans aucun bug**.

---

## 🗑️ Désinstallation

Deux méthodes simples au choix :
- Double-cliquez sur **`Desinstaller_Traduction_FR.bat`** (restaure immédiatement `resources.assets.bak`).
- Ou passez par Steam : *Clic droit sur Anvil Saga → Propriétés → Fichiers installés → Vérifier l'intégrité des fichiers du jeu*.

---

## 🛠️ Modifier ou améliorer une traduction

Toutes les lignes traduites sont librement éditables dans :
```text
Anvil_Saga_Patch_FR/donnees/traduction_fr.tsv
```
1. Ouvrez le fichier dans Excel, LibreOffice Calc, Notepad++ ou VS Code (encodage **UTF-8**).
2. Modifiez uniquement la 3ᵉ colonne (**`Francais`**) sans toucher aux colonnes `Ligne` et `Cle`.
3. Conservez les balises éventuelles (`<color=...>`, `<b>`, `<i>`, `{0}`, `{1}`, `{2}`, `#apprentice`) et les sauts de ligne internes `\n`.
4. Relancez **`Installer_Traduction_FR.bat`** pour appliquer vos modifications.

---

## ❓ Foire aux questions (FAQ)

- **Windows SmartScreen affiche un avertissement en lançant le `.bat` ?**
  Cliquez sur *Informations complémentaires* → *Exécuter quand même*. Les scripts (`Installer_Traduction_FR.bat` et `donnees/patcher.ps1`) sont entièrement en clair et consultables dans le Bloc-notes.
- **Une mise à jour Steam a remis le jeu en anglais ?**
  Relancez simplement `Installer_Traduction_FR.bat`. Le patcheur retrouve automatiquement les clés par leur identifiant.
- **Mes sauvegardes sont-elles compatibles ?**
  Oui, le patch ne modifie que les textes affichés ; vos parties en cours restent 100 % compatibles.
