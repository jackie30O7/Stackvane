# Aide de Stackvane

Stackvane vit dans la barre des menus. Il liste toutes les apps et tous les paquets de votre Mac avec leur source, leur version et leur éditeur, recherche les mises à jour et les installe pour vous.

## Le voyant de la barre des menus
- **Vert** : tout est à jour. **Rouge** : des mises à jour sont disponibles. **Cyan** : mise à jour en cours. **Creux** : vérification en cours, ou pas encore vérifié.
- Cliquez sur le voyant pour ouvrir le panneau.

## Le panneau de la barre des menus
- Liste tout ce qui a une mise à jour. Tapez pour rechercher.
- **↑ ↓** sélectionnent un élément, **Retour** ou un **double-clic** le met à jour, un **clic droit** affiche d’autres actions, **⌘F** va au champ de recherche.
- **Échap** annule la sélection ; appuyez à nouveau pour fermer le panneau.
- Les mises à jour lancées ici affichent leur progression dans le panneau, sans ouvrir la fenêtre principale.

## La fenêtre principale
- La barre latérale filtre par groupe ou par source. Les cartes du haut (mises à jour, mises à jour majeures, etc.) sont cliquables et affichent leurs éléments.
- **⌘F**, **↑ ↓**, **Retour**, le **double-clic** et le **clic droit** fonctionnent comme dans le panneau. **Échap** annule la sélection, puis la recherche.
- **⌘-clic** ou **⇧-clic** sélectionne plusieurs éléments ; **Retour** ou le bouton en haut à droite ne met alors à jour que ceux-ci.
- **{{Can't update}}** liste les éléments que Stackvane ne peut pas mettre à jour, avec la raison dans la colonne **{{Status}}**.
- Cliquez sur un titre de colonne (**{{Name}}**, **{{Source}}**, **{{Version}}** ou **{{Status}}**) pour trier la liste. Cliquez à nouveau pour inverser l’ordre.
- **{{Export List…}}** dans le menu **{{Sort and filter}}** enregistre la liste affichée dans un fichier CSV pour Numbers ou Excel.

## Mettre à jour
- Les mises à jour s’effectuent dans Stackvane avec une barre de progression.
- Quand une mise à jour demande votre mot de passe, Stackvane le demande dans sa propre fenêtre. Il n’est enregistré que si vous choisissez **{{Save in Keychain}}**.
- Certaines apps doivent être quittées avant leur mise à jour. Stackvane vous le demande d’abord.
- Faites un clic droit sur un élément et choisissez **{{Skip Version %@}}** pour ne plus être averti de cette version.
- Choisissez **{{Never Show Updates}}** pour masquer toutes les mises à jour d’un élément. Pour annuler : {{Settings}} › **{{Skipped Versions}}**.
- Faites un clic droit sur une mise à jour et choisissez **{{What's New}}** pour voir ce qui change avant de l’installer. L’option n’apparaît que si Stackvane connaît la page.

## Installer et supprimer
- Cliquez sur **+** en haut de la fenêtre principale (ou **⌘N**) pour ouvrir **{{Install Software}}**, puis saisissez un nom ou collez une adresse GitHub pour installer avec Homebrew.
- Si Homebrew ne le propose pas, utilisez **{{Look for the author's own tap}}**. La provenance s’affiche avant l’installation et seul cet élément est approuvé.
- Activez **{{Also search the App Store}}** pour inclure les résultats de l’App Store. Le texte recherché est alors envoyé à Apple. Les apps gratuites s’installent ici ; les apps payantes s’ouvrent dans l’App Store. L’outil gratuit mas est nécessaire.
- **{{More from the author of Stackvane}}** dans la barre latérale présente les autres apps de l’auteur. Si Homebrew manque sur votre Mac, Stackvane propose de télécharger son programme d’installation officiel.
- Pour utiliser le Terminal, activez **{{Use the “stackvane” command in Terminal}}** dans {{Settings}} › {{General}}, puis saisissez `stackvane help`.
- Cliquez sur l’icône de corbeille en fin de ligne (ou clic droit, **{{Uninstall…}}**) pour désinstaller. L’app est présentée avec les fichiers qu’elle laisse ; ceux que vous sélectionnez vont dans la corbeille. Ce que d’autres apps pourraient utiliser n’est pas présélectionné. Vos données iCloud et vos documents ne sont pas touchés. Les éléments Homebrew encore utilisés par d’autres paquets ne peuvent pas être supprimés.
- Chaque fichier indique pourquoi il est associé à l’app. Les données qui n’existent peut-être que sur ce Mac, comme les messages, les signets ou les machines virtuelles, sont affichées mais pas sélectionnées. Après la désinstallation, cliquez sur **{{Put Back}}** dans la même fenêtre ou dans **{{Update History}}** pour restaurer les fichiers tant que la corbeille n’est pas vidée. Une app supprimée par Homebrew doit être réinstallée.

## D’où viennent les mises à jour
- **Gestionnaires de paquets** : Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts et les extensions VS Code. Les apps de Setapp, pip, Nix et conda sont listées et laissées à leurs propres outils.
- **Apps téléchargées sur le web** : le flux de mise à jour de l’app (Sparkle ou Electron), le serveur de l’éditeur, les recettes communautaires d’OpenUpdater (synchronisées une fois par jour), les règles d’Installomator et les données de Homebrew Cask.
- **Apps faites maison** dans le dossier choisi dans {{Settings}} › {{Sources}} › {{Self-made apps folder}} : comparées à leur dossier source et à leurs versions publiées sur GitHub, Gitee, Codeberg, GitLab et sites similaires, puis recompilées depuis la source.
- Une source sans rien d’installé reste désactivée et s’active d’elle-même dès qu’un élément apparaît.

## Réglages
- **{{Style}}** : neuf apparences pour les fenêtres de Stackvane. **{{Native}}** (par défaut) suit le mode clair ou sombre et la couleur d’accentuation du Mac, comme le Finder.
- **{{General}}** : langue, ouverture à la connexion et assistant des autorisations.
- **{{Update Checks}}** : fréquence, vérification au démarrage, notifications, installation automatique des petites mises à jour des outils de développement (désactivée par défaut), dépendances Homebrew et synchronisation des recettes communautaires.
- **{{Sources}}** : désactivez une source pour la retirer de la liste, du nombre de mises à jour et du voyant.
- **{{Update History}}** : ce qui a été mis à jour, et quand.

## Autorisations
- L’assistant des autorisations s’ouvre au premier lancement. Ouvrez-le ensuite depuis **{{Settings}} › {{General}} › {{Permissions…}}**.
- **{{App Management}}** permet à Stackvane de remplacer des apps lors des mises à jour. **{{Automation}}** lui permet de quitter des apps avant leur mise à jour. Les **{{Notifications}}** vous signalent les nouvelles mises à jour.
- **{{Full Disk Access}}**: {{Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach.}}
- Chaque bouton ouvre la bonne page des Réglages Système. Une fois l’autorisation accordée, un **{{Enabled}}** vert s’affiche.

## Astuces
- Si vous êtes connecté à la CLI GitHub (`gh`), Stackvane utilise cette connexion pour vérifier GitHub, ce qui permet bien plus de vérifications par heure.
- Un problème ? Utilisez **{{Settings}} › {{Help & Support}} › {{Report a Problem…}}**.
