-- ============================================================
--  BRUTE FORCE VE HESAP KİTLEME ANALİZ SİSTEMİ
--  02 - DML: Örnek Veriler
-- ============================================================

USE BruteForceDB;
GO

-- ============================================================
-- 1. KULLANICILAR
-- ============================================================
INSERT INTO Kullanicilar
    (KullaniciAdi, Email, SifreHash, SifreTuzu, AdSoyad, AktifMi, KilitliMi, BasarisizDeneme)
VALUES
    ('admin',        'admin@sirket.com',   'A1B2C3D4E5F6789012345678901234567890HASH', 'TUZ001', 'Admin Kullanici',  1, 0,  0),
    ('ahmet.yilmaz', 'ahmet@sirket.com',   'B1B2C3D4E5F6789012345678901234567890HASH', 'TUZ002', 'Ahmet Yılmaz',    1, 0,  0),
    ('ayse.kaya',    'ayse@sirket.com',    'C1B2C3D4E5F6789012345678901234567890HASH', 'TUZ003', 'Ayşe Kaya',       1, 0,  2),
    ('mehmet.demir', 'mehmet@sirket.com',  'D1B2C3D4E5F6789012345678901234567890HASH', 'TUZ004', 'Mehmet Demir',    1, 1,  5),
    ('zeynep.oz',    'zeynep@sirket.com',  'E1B2C3D4E5F6789012345678901234567890HASH', 'TUZ005', 'Zeynep Öz',       1, 0,  0),
    ('test.kullanici','test@sirket.com',   'F1B2C3D4E5F6789012345678901234567890HASH', 'TUZ006', 'Test Hesabı',     0, 0,  0),
    ('hedef.hesap',  'hedef@sirket.com',   'G1B2C3D4E5F6789012345678901234567890HASH', 'TUZ007', 'Hedef Kullanici', 1, 1, 10),
    ('fatma.celik',  'fatma@sirket.com',   'H1B2C3D4E5F6789012345678901234567890HASH', 'TUZ008', 'Fatma Çelik',     1, 0,  1),
    ('burak.arslan', 'burak@sirket.com',   'I1B2C3D4E5F6789012345678901234567890HASH', 'TUZ009', 'Burak Arslan',    1, 0,  0),
    ('selin.kurt',   'selin@sirket.com',   'J1B2C3D4E5F6789012345678901234567890HASH', 'TUZ010', 'Selin Kurt',      1, 0,  3);
GO

-- ============================================================
-- 2. IP ADRESLERİ
-- ============================================================
INSERT INTO IPAdresleri
    (IPAdresi, Ulke, Sehir, KaraListedeMi, KaraListeTarih, KaraListeNeden)
VALUES
    ('192.168.1.100',  'Türkiye',  'İstanbul',    0, NULL,                    NULL),
    ('192.168.1.101',  'Türkiye',  'Ankara',      0, NULL,                    NULL),
    ('10.0.0.55',      'Türkiye',  'İzmir',       0, NULL,                    NULL),
    ('185.220.101.45', 'Hollanda', 'Amsterdam',   1, '2025-01-10 08:00:00',   'Brute force - 500+ deneme'),
    ('45.33.32.156',   'ABD',      'Dallas',      1, '2025-01-15 12:30:00',   'Şifre spreyi saldırısı'),
    ('103.21.244.0',   'Çin',      'Pekin',       1, '2025-01-20 09:15:00',   'Botnet trafiği'),
    ('172.16.0.10',    'Türkiye',  'Bursa',       0, NULL,                    NULL),
    ('91.108.4.0',     'Rusya',    'Moskova',     1, '2025-02-01 14:00:00',   'Kaba kuvvet - çoklu hesap'),
    ('8.8.8.8',        'ABD',      'Mountain View',0, NULL,                   NULL),
    ('194.165.16.0',   'Türkiye',  'Ankara',      0, NULL,                    NULL);
GO

-- ============================================================
-- 3. GİRİŞ DENEMELERİ
-- ============================================================

-- Başarılı normal girişler
INSERT INTO GirisDenemeleri
    (KullaniciID, IPID, DenemeZamani, BasariliMi, BasarisizlikNeden, DenenenKulAdi, UserAgent)
VALUES
    (1, 1, '2025-02-01 08:00:00', 1, NULL, 'admin',        'Mozilla/5.0 Windows Chrome/120'),
    (2, 1, '2025-02-01 08:15:00', 1, NULL, 'ahmet.yilmaz', 'Mozilla/5.0 Windows Firefox/121'),
    (3, 2, '2025-02-01 09:00:00', 1, NULL, 'ayse.kaya',    'Mozilla/5.0 MacOS Safari/17'),
    (5, 3, '2025-02-01 09:30:00', 1, NULL, 'zeynep.oz',    'Mozilla/5.0 Linux Chrome/120');

-- Başarısız denemeler - ayse.kaya yanlış şifre
INSERT INTO GirisDenemeleri
    (KullaniciID, IPID, DenemeZamani, BasariliMi, BasarisizlikNeden, DenenenKulAdi, UserAgent)
VALUES
    (3, 2, '2025-02-01 10:00:00', 0, 'YANLIS_SIFRE', 'ayse.kaya', 'Mozilla/5.0 MacOS Safari/17'),
    (3, 2, '2025-02-01 10:01:30', 0, 'YANLIS_SIFRE', 'ayse.kaya', 'Mozilla/5.0 MacOS Safari/17');

-- BRUTE FORCE: mehmet.demir → Hollanda IP (5 sn aralıkla)
INSERT INTO GirisDenemeleri
    (KullaniciID, IPID, DenemeZamani, BasariliMi, BasarisizlikNeden, DenenenKulAdi, UserAgent)
VALUES
    (4, 4, '2025-02-02 02:00:00', 0, 'YANLIS_SIFRE',  'mehmet.demir', 'python-requests/2.28.2'),
    (4, 4, '2025-02-02 02:00:05', 0, 'YANLIS_SIFRE',  'mehmet.demir', 'python-requests/2.28.2'),
    (4, 4, '2025-02-02 02:00:10', 0, 'YANLIS_SIFRE',  'mehmet.demir', 'python-requests/2.28.2'),
    (4, 4, '2025-02-02 02:00:15', 0, 'YANLIS_SIFRE',  'mehmet.demir', 'python-requests/2.28.2'),
    (4, 4, '2025-02-02 02:00:20', 0, 'YANLIS_SIFRE',  'mehmet.demir', 'python-requests/2.28.2'),
    (4, 4, '2025-02-02 02:00:25', 0, 'HESAP_KILITLI', 'mehmet.demir', 'python-requests/2.28.2');

-- BRUTE FORCE: hedef.hesap → Rusya IP (2 sn aralıkla - 10 deneme)
INSERT INTO GirisDenemeleri
    (KullaniciID, IPID, DenemeZamani, BasariliMi, BasarisizlikNeden, DenenenKulAdi, UserAgent)
VALUES
    (7, 8, '2025-02-03 03:10:00', 0, 'YANLIS_SIFRE',  'hedef.hesap', 'curl/7.68.0'),
    (7, 8, '2025-02-03 03:10:02', 0, 'YANLIS_SIFRE',  'hedef.hesap', 'curl/7.68.0'),
    (7, 8, '2025-02-03 03:10:04', 0, 'YANLIS_SIFRE',  'hedef.hesap', 'curl/7.68.0'),
    (7, 8, '2025-02-03 03:10:06', 0, 'YANLIS_SIFRE',  'hedef.hesap', 'curl/7.68.0'),
    (7, 8, '2025-02-03 03:10:08', 0, 'YANLIS_SIFRE',  'hedef.hesap', 'curl/7.68.0'),
    (7, 8, '2025-02-03 03:10:10', 0, 'YANLIS_SIFRE',  'hedef.hesap', 'curl/7.68.0'),
    (7, 8, '2025-02-03 03:10:12', 0, 'YANLIS_SIFRE',  'hedef.hesap', 'curl/7.68.0'),
    (7, 8, '2025-02-03 03:10:14', 0, 'YANLIS_SIFRE',  'hedef.hesap', 'curl/7.68.0'),
    (7, 8, '2025-02-03 03:10:16', 0, 'YANLIS_SIFRE',  'hedef.hesap', 'curl/7.68.0'),
    (7, 8, '2025-02-03 03:10:18', 0, 'HESAP_KILITLI', 'hedef.hesap', 'curl/7.68.0');

-- Var olmayan kullanıcı adı denemeleri (kullanıcı tahmini)
INSERT INTO GirisDenemeleri
    (KullaniciID, IPID, DenemeZamani, BasariliMi, BasarisizlikNeden, DenenenKulAdi, UserAgent)
VALUES
    (NULL, 4, '2025-02-02 02:30:00', 0, 'KULLANICI_YOK', 'administrator', 'python-requests/2.28.2'),
    (NULL, 4, '2025-02-02 02:30:01', 0, 'KULLANICI_YOK', 'root',          'python-requests/2.28.2'),
    (NULL, 4, '2025-02-02 02:30:02', 0, 'KULLANICI_YOK', 'superuser',     'python-requests/2.28.2'),
    (NULL, 6, '2025-02-04 05:00:00', 0, 'KULLANICI_YOK', 'admin123',      'Go-http-client/1.1'),
    (NULL, 6, '2025-02-04 05:00:01', 0, 'KULLANICI_YOK', 'test',          'Go-http-client/1.1');

-- selin.kurt 3 yanlış → 1 başarılı
INSERT INTO GirisDenemeleri
    (KullaniciID, IPID, DenemeZamani, BasariliMi, BasarisizlikNeden, DenenenKulAdi, UserAgent)
VALUES
    (10, 7, '2025-02-05 11:00:00', 0, 'YANLIS_SIFRE', 'selin.kurt', 'Mozilla/5.0 Android Chrome/120'),
    (10, 7, '2025-02-05 11:01:00', 0, 'YANLIS_SIFRE', 'selin.kurt', 'Mozilla/5.0 Android Chrome/120'),
    (10, 7, '2025-02-05 11:02:00', 0, 'YANLIS_SIFRE', 'selin.kurt', 'Mozilla/5.0 Android Chrome/120'),
    (10, 7, '2025-02-05 11:05:00', 1, NULL,           'selin.kurt', 'Mozilla/5.0 Android Chrome/120');
GO

-- ============================================================
-- 4. HESAP KİTLEMELER
-- ============================================================
INSERT INTO HesapKilitlemeler
    (KullaniciID, KilitBaslangic, KilitBitis, TetikleyenIPID, BasarisizSayisi, KilitNeden, AktifMi, KilidiAcan, KilitAcmaTarih)
VALUES
    (4, '2025-02-02 02:00:25', '2025-02-02 02:30:25', 4, 5,  'Ardışık 5 başarısız giriş - otomatik kilit', 0, 'OTOMATIK', '2025-02-02 02:30:25'),
    (4, '2025-02-02 03:15:00', NULL,                  4, 5,  'Kilit açıldıktan sonra tekrar brute force',  1, NULL,       NULL),
    (7, '2025-02-03 03:10:18', NULL,                  8, 10, 'Ardışık 10 başarısız giriş - admin kilitledi',1,NULL,       NULL);
GO

-- ============================================================
-- 5. GÜVENLİK UYARILARI
-- ============================================================
INSERT INTO GuvenlikUyarilari
    (UyariTipi, Ciddiyet, KullaniciID, IPID, UyariZamani, Aciklama, CozulduMu)
VALUES
    ('BRUTE_FORCE',   'YUKSEK', 4,    4, '2025-02-02 02:01:00',
     '185.220.101.45 IP adresinden mehmet.demir hesabına 25 saniyede 5 basarisiz giris.',       0),
    ('BRUTE_FORCE',   'KRITIK', 7,    8, '2025-02-03 03:10:10',
     '91.108.4.0 (Rusya) adresinden hedef.hesap hesabina 18 saniyede 10 basarisiz deneme.',     0),
    ('KULLANICI_YOK', 'ORTA',   NULL, 4, '2025-02-02 02:31:00',
     'Ayni IP uzerinden administrator, root, superuser gibi sistem hesaplari denendi.',          0),
    ('COKLU_IP',      'DUSUK',  3,    2, '2025-02-01 10:02:00',
     'ayse.kaya hesabina kisa surede 2 basarisiz deneme yapildi.',                              1),
    ('BRUTE_FORCE',   'KRITIK', NULL, 6, '2025-02-04 05:01:00',
     '103.21.244.0 (Cin Botnet) adresinden coklu gecersiz kullanici denemesi yapildi.',         0);
GO

-- ============================================================
-- 6. DENETİM GÜNLÜĞÜ
-- ============================================================
INSERT INTO DenetimGunlugu
    (TabloAdi, KayitID, Islem, EskiDeger, YeniDeger, DegistireKisi, DegistirmeTarih, IPAdresi)
VALUES
    ('Kullanicilar',    4, 'UPDATE',
     '{"KilitliMi":0,"BasarisizDeneme":0}', '{"KilitliMi":1,"BasarisizDeneme":5}',
     'TRIGGER_OtomatikKilit', '2025-02-02 02:00:25', '185.220.101.45'),
    ('Kullanicilar',    7, 'UPDATE',
     '{"KilitliMi":0,"BasarisizDeneme":0}', '{"KilitliMi":1,"BasarisizDeneme":10}',
     'TRIGGER_OtomatikKilit', '2025-02-03 03:10:18', '91.108.4.0'),
    ('IPAdresleri',     4, 'UPDATE',
     '{"KaraListedeMi":0}',                 '{"KaraListedeMi":1}',
     'admin', '2025-01-10 08:00:00', '192.168.1.100'),
    ('HesapKilitlemeler',1,'UPDATE',
     '{"AktifMi":1}',                       '{"AktifMi":0,"KilidiAcan":"OTOMATIK"}',
     'SISTEM', '2025-02-02 02:30:25', NULL);
GO

-- ============================================================
-- DOĞRULAMA
-- ============================================================
SELECT 'Kullanicilar'     AS Tablo, COUNT(*) AS Kayit FROM Kullanicilar    UNION ALL
SELECT 'IPAdresleri',               COUNT(*)          FROM IPAdresleri     UNION ALL
SELECT 'GirisDenemeleri',           COUNT(*)          FROM GirisDenemeleri UNION ALL
SELECT 'HesapKilitlemeler',         COUNT(*)          FROM HesapKilitlemeler UNION ALL
SELECT 'GuvenlikUyarilari',         COUNT(*)          FROM GuvenlikUyarilari UNION ALL
SELECT 'DenetimGunlugu',            COUNT(*)          FROM DenetimGunlugu;
GO

PRINT '>> 02_DML tamamlandi: Ornek veriler eklendi.';
GO
