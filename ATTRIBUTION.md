# Üçüncü Taraf İçerikler ve Lisanslar

Bilge aşağıdaki üçüncü taraf içerikleri kullanır. Kaynak kod MIT lisansı
ile yayımlanır (bkz. `LICENSE`); içerikler kendi lisanslarına tabidir.

## Veri Kümesi — CC BY 4.0

`assets/data/` (kelime kartları, anlamlar, örnek cümleler, çeviriler),
`assets/img/` (kelime illüstrasyonları), `assets/brand/` (arayüz
illüstrasyonları) ve `assets/sfx/` (arayüz ses efektleri, ambiyans):

- Kaynak: **Word Atlas contributors**
- Lisans: [Creative Commons Attribution 4.0 International (CC BY 4.0)](https://creativecommons.org/licenses/by/4.0/)
- Değişiklikler: anlam/çeviri alanları Türkçeye uyarlanmıştır;
  orijinal ses kayıtları çıkarılarak cihaz üstü TTS ile değiştirilmiştir;
  görseller WebP formatında kullanılmaktadır.
- Not: Tekil İngilizce kelimeler ve genel kelime listeleri telif
  konusu değildir; lisans yalnızca hazırlanmış içeriği kapsar.

## Ses Modeli — MIT + Apache-2.0

`assets/tts/pocket/` (ONNX model dosyaları):

- **Pocket TTS** (Kyutai) — [MIT License](https://github.com/kyutai-labs/pocket-tts)
- Çalışma zamanı: **sherpa-onnx** (k2-fsa) — Apache-2.0
- `refs/*.wav` seslendirmen referans kayıtları: **Kokoro TTS**
  (Apache-2.0, hexgrad) ile üretilmiş ve pitch-düzenlenmiştir; telifli
  insan sesi içermez.

## Yazı Tipi — SIL OFL 1.1

`assets/fonts/Nunito-Variable.ttf`: **Nunito** — The Nunito Project
Authors, SIL Open Font License 1.1 (lisans metni: `assets/fonts/OFL.txt`).

## Açık Kaynak Paketler

Flutter/Dart bağımlılıkları kendi lisanslarına tabidir; tam liste
uygulama içinde "Profil → Açık kaynak lisansları" altında görüntülenir
(`showLicensePage`).

## Çevrimiçi Ses Servisi

İsteğe bağlı "Yüksek kalite ses" özelliği, kullanıcının cihazından
Microsoft Edge "Read Aloud" servisine istek gönderir (`edge_tts`
paketi). Üretilen ses yalnızca kullanıcının cihazında çalınır ve
yeniden dağıtılmaz; özellik ayarlardan kapatılabilir ve kapalıyken
uygulama tamamen çevrimdışı çalışır.
