# Stackvane Yardımı

Stackvane menü çubuğunda yaşar. Mac’inizdeki tüm uygulamaları ve paketleri kaynağı, sürümü ve sağlayıcısıyla listeler, güncellemeleri denetler ve sizin için yükler.

## Menü çubuğu ışığı
- **Yeşil**: her şey güncel. **Kırmızı**: güncelleme var. **Camgöbeği**: güncelleniyor. **İçi boş**: denetleniyor ya da henüz denetlenmedi.
- Paneli açmak için ışığa tıklayın.

## Menü çubuğu paneli
- Güncellemesi olan her şeyi listeler. Aramak için yazmaya başlayın.
- **↑ ↓** öğe seçer, **Return** ya da **çift tıklama** günceller, **sağ tıklama** diğer işlemleri gösterir, **⌘F** arama alanına gider.
- **Esc** seçimi kaldırır; yeniden basınca panel kapanır.
- Buradan başlatılan güncellemeler ilerlemeyi ana pencereyi açmadan panelde gösterir.

## Ana pencere
- Kenar çubuğu gruba ya da kaynağa göre süzer. Üstteki kartlar (güncellemeler, büyük güncellemeler vb.) tıklanınca öğelerini gösterir.
- **⌘F**, **↑ ↓**, **Return**, **çift tıklama** ve **sağ tıklama** paneldeki gibi çalışır. **Esc** önce seçimi, sonra aramayı temizler.
- **⌘** veya **⇧** basılıyken tıklayarak birden çok öğe seçin; **Return** ya da sağ üstteki düğme yalnızca bunları günceller.
- **{{Can't update}}**, Stackvane'in güncelleyemediği öğeleri listeler; nedeni **{{Status}}** sütununda yazar.
- Bir sütuna göre sıralamak için başlığına (**{{Name}}**, **{{Source}}**, **{{Version}}** veya **{{Status}}**) tıklayın. Sırayı tersine çevirmek için yeniden tıklayın.
- **{{Sort and filter}}** menüsündeki **{{Export List…}}**, görüntülediğiniz listeyi Numbers veya Excel için CSV dosyası olarak kaydeder.

## Güncelleme
- Güncellemeler Stackvane içinde ilerleme çubuğuyla çalışır.
- Bir güncelleme parolanızı isterse Stackvane kendi penceresinde sorar. Parola yalnızca **{{Save in Keychain}}** seçeneğini seçerseniz kaydedilir.
- Bazı uygulamaların güncellenmeden önce kapatılması gerekir. Stackvane önce size sorar.
- Bir öğeye sağ tıklayıp **{{Skip Version %@}}** seçeneğini seçerseniz o sürüm için artık hatırlatma almazsınız.
- Bir öğenin tüm güncellemelerini gizlemek için **{{Never Show Updates}}** seçeneğini kullanın. {{Settings}} › **{{Skipped Versions}}** bölümünden geri alabilirsiniz.
- Güncellemeden önce nelerin değiştiğini görmek için bir güncellemeye sağ tıklayıp **{{What's New}}** seçeneğini kullanın. Yalnızca Stackvane sayfayı biliyorsa görünür.

## Yükleme ve kaldırma
- Ana pencerenin üstündeki **+** düğmesine tıklayarak (veya **⌘N** ile) **{{Install Software}}** penceresini açın; Homebrew ile yüklemek için bir ad yazın veya GitHub adresi yapıştırın.
- Homebrew’da yoksa **{{Look for the author's own tap}}** seçeneğini kullanın. Yüklemeden önce kaynak gösterilir ve yalnızca o öğeye güvenilir.
- App Store sonuçlarını da görmek için **{{Also search the App Store}}** seçeneğini açın. Arama metniniz o zaman Apple’a gönderilir. Ücretsiz uygulamalar buradan yüklenir, ücretli olanlar App Store’da açılır. Ücretsiz mas aracı gerekir.
- Kenar çubuğundaki **{{More from the author of Stackvane}}** geliştiricinin diğer uygulamalarını listeler. Mac’inizde Homebrew yoksa Stackvane resmi yükleyiciyi indirmeyi önerir.
- Terminal’den kullanmak için {{Settings}} › {{General}} bölümünde **{{Use the “stackvane” command in Terminal}}** seçeneğini açın, ardından `stackvane help` yazın.
- Kaldırmak için satırın sonundaki çöp sepeti simgesine tıklayın (veya sağ tıklayıp **{{Uninstall…}}** seçin). Uygulama, geride bıraktığı dosyalarla birlikte listelenir; seçilenler Çöp Sepeti’ne taşınır. Başka uygulamaların kullanabileceği öğeler önceden seçilmez. iCloud verilerinize ve belgelerinize dokunulmaz. Başka paketlerin kullandığı Homebrew öğeleri kaldırılamaz.
- Her dosyanın neden bu uygulamayla eşleştirildiği gösterilir. Mesajlar, yer imleri veya sanal makineler gibi yalnızca bu Mac’te bulunabilecek veriler listelenir ama seçilmez. Kaldırdıktan sonra, Çöp Sepeti’ni boşaltana kadar aynı pencerede veya **{{Update History}}** bölümünde **{{Put Back}}** düğmesini tıklayarak dosyaları geri yükleyebilirsiniz. Homebrew’un kaldırdığı uygulama yeniden yüklenmelidir.

## Güncellemeler nereden gelir
- **Paket yöneticileri**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts ve VS Code uzantıları. Setapp, pip, Nix ve conda uygulamaları yalnızca listelenir ve kendi araçlarına bırakılır.
- **Web’den indirilen uygulamalar**: uygulamanın kendi güncelleme kaynağı (Sparkle veya Electron), geliştiricinin sunucusu, OpenUpdater topluluk tarifleri (günde bir kez eşzamanlanır), Installomator kuralları ve Homebrew Cask verileri.
- **Kendi yaptığınız uygulamalar** ({{Settings}} › {{Sources}} › {{Self-made apps folder}} bölümünde seçtiğiniz klasörde): kaynak klasörleri ve GitHub, Gitee, Codeberg, GitLab gibi sitelerdeki sürümleriyle karşılaştırılır, ardından kaynaktan yeniden derlenir.
- Hiçbir şey kurulu olmayan bir kaynak kapalı kalır, bir şey belirince kendiliğinden açılır.

## Ayarlar
- **{{Style}}**: Stackvane pencereleri için dokuz görünüm. Varsayılan **{{Native}}**, Finder gibi Mac’in açık veya koyu modunu ve vurgu rengini izler.
- **{{General}}**: dil, oturum açılınca başlatma ve izin sihirbazı.
- **{{Update Checks}}**: ne sıklıkla denetleneceği, açılışta denetleme, bildirimler, geliştirici araçlarının küçük güncellemelerini otomatik yükleme (varsayılan olarak kapalı), Homebrew bağımlılıkları ve topluluk tariflerinin eşzamanlanması.
- **{{Sources}}**: bir kaynağı kapatarak listeden, güncelleme sayısından ve ışıktan çıkarın.
- **{{Update History}}**: neyin ne zaman güncellendiği.

## İzinler
- İzin sihirbazı Stackvane’i ilk açtığınızda açılır. Daha sonra **{{Settings}} › {{General}} › {{Permissions…}}** ile açabilirsiniz.
- **{{App Management}}**, Stackvane’in güncellerken uygulamaları değiştirmesini sağlar. **{{Automation}}**, güncellemeden önce uygulamaları kapatmasını sağlar. **{{Notifications}}** yeni güncellemeleri bildirir.
- **{{Full Disk Access}}**: {{Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach.}}
- Her düğme Sistem Ayarları’nda doğru sayfayı açar. İzin açıldığında yeşil **{{Enabled}}** görünür.

## İpuçları
- GitHub CLI’ye (`gh`) giriş yaptıysanız Stackvane, GitHub denetimlerinde bu girişi kullanır; saatte çok daha fazla denetim yapılabilir.
- Bir sorun mu buldunuz? **{{Settings}} › {{Help & Support}} › {{Report a Problem…}}** kullanın.
