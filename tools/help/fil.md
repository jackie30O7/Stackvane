# Tulong sa Stackvane

Nasa menu bar ang Stackvane. Ipinapakita nito ang lahat ng app at package sa iyong Mac kasama ang pinagmulan, bersyon at gumawa, tumitingin ng mga update at ini-install ang mga ito para sa iyo.

## Ang ilaw sa menu bar
- **Berde**: updated na ang lahat. **Pula**: may mga update. **Cyan**: nag-a-update. **Butas**: tinitingnan pa, o hindi pa natitingnan.
- I-click ang ilaw para buksan ang panel.

## Ang panel sa menu bar
- Ipinapakita ang lahat ng may update. Mag-type lang para maghanap.
- **↑ ↓** para pumili, **Return** o **double-click** para i-update, **right-click** para sa iba pang aksyon, **⌘F** para pumunta sa search field.
- **Esc** para alisin ang pagpili; pindutin ulit para isara ang panel.
- Ang mga update na sinimulan dito ay nagpapakita ng progreso sa panel mismo, nang hindi binubuksan ang pangunahing window.

## Ang pangunahing window
- Sinasala ng sidebar ayon sa grupo o pinagmulan. Puwedeng i-click ang mga card sa itaas (mga update, malalaking update, at iba pa) para makita ang mga item nila.
- Ang **⌘F**, **↑ ↓**, **Return**, **double-click** at **right-click** ay gumagana gaya ng sa panel. Inaalis ng **Esc** ang pagpili, tapos ang paghahanap.
- Mag-**⌘-click** o **⇧-click** para pumili ng ilang item; ang **Return** o ang button sa kanang itaas ay mag-a-update lang sa mga iyon.
- Nakalista sa **{{Can't update}}** ang mga item na hindi maa-update ng Stackvane, at nasa column na **{{Status}}** ang dahilan.
- I-click ang pamagat ng column (**{{Name}}**, **{{Source}}**, **{{Version}}** o **{{Status}}**) para pagbukud-bukurin ayon dito. I-click ulit para baligtarin ang ayos.
- Sine-save ng **{{Export List…}}** sa menu na **{{Sort and filter}}** ang nakikitang listahan bilang CSV file para sa Numbers o Excel.

## Pag-update
- Tumatakbo ang mga update sa loob ng Stackvane na may progress bar.
- Kapag kailangan ng update ang iyong password, hihingin ito ng Stackvane sa sarili nitong window. Sine-save lang ito kung pipiliin mo ang **{{Save in Keychain}}**.
- May mga app na kailangang isara bago i-update. Magtatanong muna ang Stackvane.
- I-right-click ang isang item at piliin ang **{{Skip Version %@}}** para hindi ka na paalalahanan tungkol sa bersyong iyon.
- Piliin ang **{{Never Show Updates}}** para itago ang lahat ng update ng isang item. Ibalik ito sa {{Settings}} › **{{Skipped Versions}}**.
- I-right-click ang isang update at piliin ang **{{What's New}}** para makita ang mga nagbago bago mag-update. Lumalabas lang ito kapag alam ng Stackvane ang page.

## Pag-install at pag-alis
- I-click ang **+** sa itaas ng pangunahing window (o pindutin ang **⌘N**) para buksan ang **{{Install Software}}**, saka mag-type ng pangalan o mag-paste ng address sa GitHub para mag-install gamit ang Homebrew.
- Kung wala ito sa Homebrew, gamitin ang **{{Look for the author's own tap}}**. Ipinapakita ang pinagmulan bago mag-install, at ang item na iyon lang ang pinagkakatiwalaan.
- I-on ang **{{Also search the App Store}}** para isama ang mga resulta ng App Store. Ipapadala sa Apple ang hinahanap mo. Mai-install dito ang mga libreng app; bubukas sa App Store ang mga may bayad. Kailangan nito ang libreng tool na mas.
- Nakalista sa **{{More from the author of Stackvane}}** sa sidebar ang iba pang app ng gumawa. Kung walang Homebrew ang Mac mo, iaalok ng Stackvane na i-download ang opisyal na installer nito.
- Para magamit sa Terminal, i-on ang **{{Use the “stackvane” command in Terminal}}** sa {{Settings}} › {{General}}, saka i-type ang `stackvane help`.
- I-click ang icon ng basurahan sa dulo ng row (o i-right-click at piliin ang **{{Uninstall…}}**) para mag-uninstall. Ipinapakita ang app kasama ang mga file na iniwan nito; mapupunta sa Trash ang mga napili. Hindi agad napipili ang maaaring ginagamit ng ibang app. Hindi gagalawin ang iCloud data at mga dokumento mo. Hindi maaalis ang mga item ng Homebrew na ginagamit pa ng ibang package.
- Ipinapakita ng bawat file kung bakit itinuring itong sa app. Nakalista pero hindi nakapili ang data na maaaring nasa Mac na ito lang, tulad ng mga mensahe, bookmark o virtual machine. Pagkatapos mag-uninstall, i-click ang **{{Put Back}}** sa parehong window o sa **{{Update History}}** para maibalik ang mga file hangga’t hindi mo inaalisan ng laman ang Trash. Kailangang i-install muli ang app na inalis ng Homebrew.

## Saan nanggagaling ang mga update
- **Mga package manager**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts at mga extension ng VS Code. Ang mga app mula sa Setapp, pip, Nix at conda ay nakalista lang at ipinauubaya sa sarili nilang mga tool.
- **Mga app na na-download sa web**: ang sariling update feed ng app (Sparkle o Electron), ang server ng gumawa, mga recipe ng komunidad mula sa OpenUpdater (na-si-sync isang beses sa isang araw), mga patakaran ng Installomator at data ng Homebrew Cask.
- **Mga app na ikaw ang gumawa** sa folder na itinakda mo sa {{Settings}} › {{Sources}} › {{Self-made apps folder}}: ikinukumpara sa kanilang source folder at sa mga release sa GitHub, Gitee, Codeberg, GitLab at mga katulad na site, saka binubuo muli mula sa source.
- Nananatiling naka-off ang pinagmulang walang naka-install, at kusang bumubukas kapag may lumitaw.

## Mga setting
- **{{Style}}**: siyam hitsura para sa mga window ng Stackvane. Ang **{{Native}}** (default) ay sumusunod sa light o dark mode at accent color ng Mac, gaya ng Finder.
- **{{General}}**: wika, buksan sa pag-log in, at ang permission wizard.
- **{{Update Checks}}**: gaano kadalas titingin, tumingin sa pagbukas, mga notification, awtomatikong pag-install ng maliliit na update ng mga developer tool (naka-off bilang default), mga dependency ng Homebrew, at pag-sync ng mga recipe ng komunidad.
- **{{Sources}}**: i-off ang isang pinagmulan para alisin ito sa listahan, sa bilang ng update at sa ilaw.
- **{{Update History}}**: ano ang na-update, at kailan.

## Mga pahintulot
- Bumubukas ang permission wizard sa unang pagbukas ng Stackvane. Sa susunod, buksan ito mula sa **{{Settings}} › {{General}} › {{Permissions…}}**.
- Pinapayagan ng **{{App Management}}** ang Stackvane na palitan ang mga app kapag nag-a-update. Pinapayagan ng **{{Automation}}** na isara ang mga app bago i-update. Sinasabi sa iyo ng **{{Notifications}}** ang mga bagong update.
- **{{Full Disk Access}}**: {{Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach.}}
- Binubuksan ng bawat button ang tamang pahina sa System Settings. Kapag naka-on na ang pahintulot, may lalabas na berdeng **{{Enabled}}**.

## Mga tip
- Kung naka-sign in ka sa GitHub CLI (`gh`), gagamitin ng Stackvane ang sign-in na iyon sa pagtingin sa GitHub, kaya mas marami itong matitingnan bawat oras.
- May nakitang problema? Gamitin ang **{{Settings}} › {{Help & Support}} › {{Report a Problem…}}**.
