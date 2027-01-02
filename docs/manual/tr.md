# Stackvane Kullanım Kılavuzu

*[All languages · 所有語言](README.md)*

## Kurulum

1. `Stackvane.dmg` dosyasını [Releases](https://github.com/jackie30O7/Stackvane/releases/latest) sayfasından indirip açın ve **Stackvane**’i Uygulamalar kısayoluna sürükleyin.
2. Stackvane Apple tarafından onaylanmadığı için (kendinden imzalı sertifika) macOS ilk açılışta engeller. Bir kez açın, ardından **Sistem Ayarları → Gizlilik ve Güvenlik** bölümünde **Yine de Aç**’a tıklayın.
3. Ekranın ortasında izin sihirbazı açılır. Yukarıdan aşağıya tamamlayın.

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
- **Güncellenemez**, Stackvane'in güncelleyemediği öğeleri listeler; nedeni **Durum** sütununda yazar.
- Bir sütuna göre sıralamak için başlığına (**Ad**, **Kaynak**, **Sürüm** veya **Durum**) tıklayın. Sırayı tersine çevirmek için yeniden tıklayın.
- **Sırala ve filtrele** menüsündeki **Listeyi Dışa Aktar…**, görüntülediğiniz listeyi Numbers veya Excel için CSV dosyası olarak kaydeder.

## Güncelleme
- Güncellemeler Stackvane içinde ilerleme çubuğuyla çalışır.
- Bir güncelleme parolanızı isterse Stackvane kendi penceresinde sorar. Parola yalnızca **Anahtar Zinciri’ne kaydet** seçeneğini seçerseniz kaydedilir.
- Bazı uygulamaların güncellenmeden önce kapatılması gerekir. Stackvane önce size sorar.
- Bir öğeye sağ tıklayıp **… Sürümünü Atla** seçeneğini seçerseniz o sürüm için artık hatırlatma almazsınız.
- Bir öğenin tüm güncellemelerini gizlemek için **Güncellemeleri Asla Gösterme** seçeneğini kullanın. Ayarlar › **Atlanan Sürümler** bölümünden geri alabilirsiniz.
- Güncellemeden önce nelerin değiştiğini görmek için bir güncellemeye sağ tıklayıp **Yenilikler** seçeneğini kullanın. Yalnızca Stackvane sayfayı biliyorsa görünür.

## Yükleme ve kaldırma
- Ana pencerenin üstündeki **+** düğmesine tıklayarak (veya **⌘N** ile) **Yazılım Yükle** penceresini açın; Homebrew ile yüklemek için bir ad yazın veya GitHub adresi yapıştırın.
- Homebrew’da yoksa **Geliştiricinin kendi tap’ini ara** seçeneğini kullanın. Yüklemeden önce kaynak gösterilir ve yalnızca o öğeye güvenilir.
- App Store sonuçlarını da görmek için **App Store’da da ara** seçeneğini açın. Arama metniniz o zaman Apple’a gönderilir. Ücretsiz uygulamalar buradan yüklenir, ücretli olanlar App Store’da açılır. Ücretsiz mas aracı gerekir.
- Kenar çubuğundaki **Stackvane’in geliştiricisinden diğerleri** geliştiricinin diğer uygulamalarını listeler. Mac’inizde Homebrew yoksa Stackvane resmi yükleyiciyi indirmeyi önerir.
- Terminal’den kullanmak için Ayarlar › Genel bölümünde **Terminal’de “stackvane” komutunu kullan** seçeneğini açın, ardından `stackvane help` yazın.
- Kaldırmak için satırın sonundaki çöp sepeti simgesine tıklayın (veya sağ tıklayıp **Kaldır…** seçin). Uygulama, geride bıraktığı dosyalarla birlikte listelenir; seçilenler Çöp Sepeti’ne taşınır. Başka uygulamaların kullanabileceği öğeler önceden seçilmez. iCloud verilerinize ve belgelerinize dokunulmaz. Başka paketlerin kullandığı Homebrew öğeleri kaldırılamaz.
- Her dosyanın neden bu uygulamayla eşleştirildiği gösterilir. Mesajlar, yer imleri veya sanal makineler gibi yalnızca bu Mac’te bulunabilecek veriler listelenir ama seçilmez. Kaldırdıktan sonra, Çöp Sepeti’ni boşaltana kadar aynı pencerede veya **Güncelleme Geçmişi** bölümünde **Geri Koy** düğmesini tıklayarak dosyaları geri yükleyebilirsiniz. Homebrew’un kaldırdığı uygulama yeniden yüklenmelidir.

## Güncellemeler nereden gelir
- **Paket yöneticileri**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts ve VS Code uzantıları. Setapp, pip, Nix ve conda uygulamaları yalnızca listelenir ve kendi araçlarına bırakılır.
- **Web’den indirilen uygulamalar**: uygulamanın kendi güncelleme kaynağı (Sparkle veya Electron), geliştiricinin sunucusu, OpenUpdater topluluk tarifleri (günde bir kez eşzamanlanır), Installomator kuralları ve Homebrew Cask verileri.
- **Kendi yaptığınız uygulamalar** (Ayarlar › Kaynaklar › Kendi uygulamalarınızın klasörü bölümünde seçtiğiniz klasörde): kaynak klasörleri ve GitHub, Gitee, Codeberg, GitLab gibi sitelerdeki sürümleriyle karşılaştırılır, ardından kaynaktan yeniden derlenir.
- Hiçbir şey kurulu olmayan bir kaynak kapalı kalır, bir şey belirince kendiliğinden açılır.

## Ayarlar
- **Stil**: Stackvane pencereleri için dokuz görünüm. Varsayılan **Yerel**, Finder gibi Mac’in açık veya koyu modunu ve vurgu rengini izler.
- **Genel**: dil, oturum açılınca başlatma ve izin sihirbazı.
- **Güncelleme Denetimi**: ne sıklıkla denetleneceği, açılışta denetleme, bildirimler, geliştirici araçlarının küçük güncellemelerini otomatik yükleme (varsayılan olarak kapalı), Homebrew bağımlılıkları ve topluluk tariflerinin eşzamanlanması.
- **Kaynaklar**: bir kaynağı kapatarak listeden, güncelleme sayısından ve ışıktan çıkarın.
- **Güncelleme Geçmişi**: neyin ne zaman güncellendiği.

## İzinler
- İzin sihirbazı Stackvane’i ilk açtığınızda açılır. Daha sonra **Ayarlar › Genel › İzinler…** ile açabilirsiniz.
- **Uygulama Yönetimi**, Stackvane’in güncellerken uygulamaları değiştirmesini sağlar. **Otomasyon**, güncellemeden önce uygulamaları kapatmasını sağlar. **Bildirimler** yeni güncellemeleri bildirir.
- **Tam Disk Erişimi**: Bir uygulamanın geride bıraktığı her şeyi kaldırmak için gerekir. Bu izin olmadan macOS diğer uygulamaların verilerine dokundurmaz.
- Her düğme Sistem Ayarları’nda doğru sayfayı açar. İzin açıldığında yeşil **Etkin** görünür.

## İpuçları
- GitHub CLI’ye (`gh`) giriş yaptıysanız Stackvane, GitHub denetimlerinde bu girişi kullanır; saatte çok daha fazla denetim yapılabilir.
- Bir sorun mu buldunuz? **Ayarlar › Yardım ve Destek › Sorun Bildir…** kullanın.
