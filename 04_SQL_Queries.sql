-- ============================================================
--  BRUTE FORCE VE HESAP KİTLEME ANALİZ SİSTEMİ
--  04 - SQL SORGULARI: Temel ve İleri Düzey
-- ============================================================

USE BruteForceDB;
GO

-- ============================================================
--  TEMEL SORGULAR
-- ============================================================

-- 1. Tüm kullanıcıları listele
SELECT KullaniciID, KullaniciAdi, Email, AktifMi, KilitliMi, BasarisizDeneme
FROM   Kullanicilar
ORDER  BY KullaniciID;

-- 2. Kilitli hesapları getir
SELECT KullaniciAdi, Email, BasarisizDeneme
FROM   Kullanicilar
WHERE  KilitliMi = 1;

-- 3. Kara listedeki IP'leri getir
SELECT IPAdresi, Ulke, KaraListeTarih, KaraListeNeden
FROM   IPAdresleri
WHERE  KaraListedeMi = 1
ORDER  BY KaraListeTarih DESC;

-- 4. Son 10 giriş denemesini getir
SELECT TOP 10
    gd.DenemeID,
    gd.DenenenKulAdi,
    ip.IPAdresi,
    gd.DenemeZamani,
    gd.BasariliMi,
    gd.BasarisizlikNeden
FROM   GirisDenemeleri gd
INNER  JOIN IPAdresleri ip ON gd.IPID = ip.IPID
ORDER  BY gd.DenemeZamani DESC;

-- 5. Belirli bir IP'nin tüm denemelerini listele
SELECT
    gd.DenemeZamani,
    gd.DenenenKulAdi,
    gd.BasariliMi,
    gd.BasarisizlikNeden,
    gd.UserAgent
FROM   GirisDenemeleri gd
INNER  JOIN IPAdresleri ip ON gd.IPID = ip.IPID
WHERE  ip.IPAdresi = '185.220.101.45'
ORDER  BY gd.DenemeZamani;

-- 6. Aktif güvenlik uyarılarını getir (çözülmemiş)
SELECT
    UyariID, UyariTipi, Ciddiyet, UyariZamani, Aciklama
FROM   GuvenlikUyarilari
WHERE  CozulduMu = 0
ORDER  BY
    CASE Ciddiyet
        WHEN 'KRITIK' THEN 1
        WHEN 'YUKSEK' THEN 2
        WHEN 'ORTA'   THEN 3
        ELSE               4
    END,
    UyariZamani DESC;

-- ============================================================
--  ORTA DÜZEY SORGULAR (JOIN + GROUP BY)
-- ============================================================

-- 7. Her IP'nin başarısız deneme sayısı (JOIN + GROUP BY)
SELECT
    ip.IPAdresi,
    ip.Ulke,
    ip.KaraListedeMi,
    COUNT(gd.DenemeID)  AS BasarisizDeneme
FROM   IPAdresleri ip
LEFT   JOIN GirisDenemeleri gd
         ON ip.IPID = gd.IPID AND gd.BasariliMi = 0
GROUP  BY ip.IPID, ip.IPAdresi, ip.Ulke, ip.KaraListedeMi
HAVING COUNT(gd.DenemeID) > 0
ORDER  BY BasarisizDeneme DESC;

-- 8. Kullanıcı başına toplam/başarılı/başarısız giriş özeti
SELECT
    k.KullaniciAdi,
    COUNT(gd.DenemeID)                                      AS ToplamDeneme,
    SUM(CASE WHEN gd.BasariliMi = 1 THEN 1 ELSE 0 END)     AS BasariliGiris,
    SUM(CASE WHEN gd.BasariliMi = 0 THEN 1 ELSE 0 END)     AS BasarisizGiris,
    k.KilitliMi
FROM   Kullanicilar k
LEFT   JOIN GirisDenemeleri gd ON k.KullaniciID = gd.KullaniciID
GROUP  BY k.KullaniciID, k.KullaniciAdi, k.KilitliMi
ORDER  BY BasarisizGiris DESC;

-- 9. Kilitlenme geçmişi - kullanıcı ve IP bilgileriyle
SELECT
    k.KullaniciAdi,
    hk.KilitBaslangic,
    hk.KilitBitis,
    hk.BasarisizSayisi,
    hk.KilitNeden,
    hk.AktifMi,
    ip.IPAdresi         AS TetikleyenIP,
    ip.Ulke
FROM   HesapKilitlemeler hk
INNER  JOIN Kullanicilar k  ON hk.KullaniciID   = k.KullaniciID
LEFT   JOIN IPAdresleri  ip ON hk.TetikleyenIPID = ip.IPID
ORDER  BY hk.KilitBaslangic DESC;

-- 10. Ülkeye göre saldırı istatistikleri
SELECT
    ip.Ulke,
    COUNT(gd.DenemeID)              AS ToplamDeneme,
    COUNT(DISTINCT ip.IPID)         AS FarkliIPSayisi,
    COUNT(DISTINCT gd.KullaniciID)  AS HedeflenenHesap
FROM   GirisDenemeleri gd
INNER  JOIN IPAdresleri ip ON gd.IPID = ip.IPID
WHERE  gd.BasariliMi = 0
GROUP  BY ip.Ulke
ORDER  BY ToplamDeneme DESC;

-- ============================================================
--  İLERİ DÜZEY SORGULAR
-- ============================================================

-- 11. WINDOW FUNCTION: Her kullanıcı için sıralı giriş denemeleri
--     (row_number ile brute force zincirini göster)
SELECT
    k.KullaniciAdi,
    gd.DenemeZamani,
    gd.BasariliMi,
    gd.BasarisizlikNeden,
    ip.IPAdresi,
    ROW_NUMBER() OVER (
        PARTITION BY gd.KullaniciID
        ORDER BY gd.DenemeZamani
    ) AS DenemeNo,
    LAG(gd.DenemeZamani) OVER (
        PARTITION BY gd.KullaniciID
        ORDER BY gd.DenemeZamani
    ) AS OncekiDeneme,
    DATEDIFF(SECOND,
        LAG(gd.DenemeZamani) OVER (
            PARTITION BY gd.KullaniciID ORDER BY gd.DenemeZamani
        ),
        gd.DenemeZamani
    ) AS SaniyeFarki
FROM   GirisDenemeleri gd
INNER  JOIN Kullanicilar k  ON gd.KullaniciID = k.KullaniciID
INNER  JOIN IPAdresleri  ip ON gd.IPID        = ip.IPID
ORDER  BY k.KullaniciAdi, gd.DenemeZamani;

-- 12. CTE: Ardışık başarısız denemeleri zincirleme tespit et
WITH BasarisizZincir AS (
    SELECT
        gd.KullaniciID,
        gd.IPID,
        gd.DenemeZamani,
        gd.BasariliMi,
        ROW_NUMBER() OVER (
            PARTITION BY gd.KullaniciID, gd.IPID
            ORDER BY gd.DenemeZamani
        ) AS SiraNo,
        COUNT(*) OVER (
            PARTITION BY gd.KullaniciID, gd.IPID
        ) AS ToplamArdisik
    FROM GirisDenemeleri gd
    WHERE gd.BasariliMi = 0
)
SELECT
    k.KullaniciAdi,
    ip.IPAdresi,
    bz.ToplamArdisik AS ArdisikBasarisizDeneme,
    MIN(bz.DenemeZamani) AS IlkDeneme,
    MAX(bz.DenemeZamani) AS SonDeneme,
    DATEDIFF(SECOND, MIN(bz.DenemeZamani), MAX(bz.DenemeZamani)) AS SureSaniye
FROM   BasarisizZincir bz
INNER  JOIN Kullanicilar k  ON bz.KullaniciID = k.KullaniciID
INNER  JOIN IPAdresleri  ip ON bz.IPID        = ip.IPID
GROUP  BY k.KullaniciAdi, ip.IPAdresi, bz.ToplamArdisik
HAVING bz.ToplamArdisik >= 3
ORDER  BY ArdisikBasarisizDeneme DESC;

-- 13. SUBQUERY: Ortalamanın üzerinde saldırı alan kullanıcılar
SELECT
    k.KullaniciAdi,
    k.Email,
    COUNT(gd.DenemeID) AS BasarisizDeneme
FROM   Kullanicilar k
INNER  JOIN GirisDenemeleri gd ON k.KullaniciID = gd.KullaniciID
WHERE  gd.BasariliMi = 0
GROUP  BY k.KullaniciID, k.KullaniciAdi, k.Email
HAVING COUNT(gd.DenemeID) > (
    SELECT AVG(BasarisizSayac) FROM (
        SELECT COUNT(*) AS BasarisizSayac
        FROM   GirisDenemeleri
        WHERE  BasariliMi = 0
        GROUP  BY KullaniciID
    ) AS Alt
)
ORDER  BY BasarisizDeneme DESC;

-- 14. PIVOT: Ülke bazında günlük saldırı sayısı
SELECT *
FROM (
    SELECT
        ip.Ulke,
        CONVERT(DATE, gd.DenemeZamani) AS GunTarihi,
        gd.DenemeID
    FROM   GirisDenemeleri gd
    INNER  JOIN IPAdresleri ip ON gd.IPID = ip.IPID
    WHERE  gd.BasariliMi = 0
) AS Kaynak
PIVOT (
    COUNT(DenemeID)
    FOR Ulke IN ([Türkiye], [Hollanda], [ABD], [Çin], [Rusya])
) AS PivotSonuc
ORDER BY GunTarihi;

-- 15. WINDOW - Kümülatif saldırı sayısı (zaman içinde büyüme)
SELECT
    CONVERT(DATE, DenemeZamani)         AS Tarih,
    COUNT(*)                            AS GunlukSaldiri,
    SUM(COUNT(*)) OVER (
        ORDER BY CONVERT(DATE, DenemeZamani)
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    )                                   AS KumulatifToplam
FROM   GirisDenemeleri
WHERE  BasariliMi = 0
GROUP  BY CONVERT(DATE, DenemeZamani)
ORDER  BY Tarih;

-- 16. Fonksiyon ile risk skoru sıralaması
SELECT
    ip.IPAdresi,
    ip.Ulke,
    ip.KaraListedeMi,
    dbo.fn_IPRiskSkoru(ip.IPID)         AS RiskSkoru,
    CASE
        WHEN dbo.fn_IPRiskSkoru(ip.IPID) >= 75 THEN 'KRİTİK'
        WHEN dbo.fn_IPRiskSkoru(ip.IPID) >= 50 THEN 'YÜKSEK'
        WHEN dbo.fn_IPRiskSkoru(ip.IPID) >= 25 THEN 'ORTA'
        ELSE                                         'DÜŞÜK'
    END AS RiskSeviyesi
FROM   IPAdresleri ip
ORDER  BY RiskSkoru DESC;

GO
PRINT '>> 04_SQL_Queries tamamlandi.';
GO
