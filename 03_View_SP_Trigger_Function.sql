-- ============================================================
--  BRUTE FORCE VE HESAP KİTLEME ANALİZ SİSTEMİ
--  03 - VIEW / STORED PROCEDURE / TRIGGER / FUNCTION
-- ============================================================

USE BruteForceDB;
GO

-- ============================================================
--  V I E W L A R
-- ============================================================

-- ------------------------------------------------------------
-- VIEW 1: vw_AktifKilitliHesaplar
-- Şu an kilitli olan hesapları gösterir
-- ------------------------------------------------------------
CREATE VIEW vw_AktifKilitliHesaplar AS
SELECT
    k.KullaniciID,
    k.KullaniciAdi,
    k.Email,
    k.BasarisizDeneme,
    hk.KilitBaslangic,
    hk.BasarisizSayisi        AS KilitlemedenemeSayisi,
    hk.KilitNeden,
    ip.IPAdresi               AS TetikleyenIP,
    ip.Ulke                   AS SaldiriUlkesi,
    DATEDIFF(MINUTE, hk.KilitBaslangic, GETDATE()) AS KacDakikadir
FROM Kullanicilar k
INNER JOIN HesapKilitlemeler hk ON k.KullaniciID = hk.KullaniciID
LEFT  JOIN IPAdresleri       ip ON hk.TetikleyenIPID = ip.IPID
WHERE k.KilitliMi  = 1
  AND hk.AktifMi   = 1;
GO

-- ------------------------------------------------------------
-- VIEW 2: vw_SonSaldiriOzeti
-- Son 24 saatin brute force özeti
-- ------------------------------------------------------------
CREATE VIEW vw_SonSaldiriOzeti AS
SELECT
    ip.IPAdresi,
    ip.Ulke,
    ip.KaraListedeMi,
    COUNT(*)                                        AS ToplamDeneme,
    SUM(CASE WHEN gd.BasariliMi = 0 THEN 1 ELSE 0 END) AS BasarisizDeneme,
    SUM(CASE WHEN gd.BasariliMi = 1 THEN 1 ELSE 0 END) AS BasariliGiris,
    MIN(gd.DenemeZamani)                            AS IlkDeneme,
    MAX(gd.DenemeZamani)                            AS SonDeneme,
    COUNT(DISTINCT gd.KullaniciID)                  AS HedeflenenHesapSayisi
FROM GirisDenemeleri gd
INNER JOIN IPAdresleri ip ON gd.IPID = ip.IPID
WHERE gd.DenemeZamani >= DATEADD(HOUR, -24, GETDATE())
GROUP BY ip.IPID, ip.IPAdresi, ip.Ulke, ip.KaraListedeMi;
GO

-- ------------------------------------------------------------
-- VIEW 3: vw_KullaniciBruteForceRisk
-- Her kullanıcı için risk durumu
-- ------------------------------------------------------------
CREATE VIEW vw_KullaniciBruteForceRisk AS
SELECT
    k.KullaniciID,
    k.KullaniciAdi,
    k.KilitliMi,
    k.BasarisizDeneme,
    COUNT(gd.DenemeID)  AS Son1SaatDeneme,
    CASE
        WHEN k.KilitliMi = 1              THEN 'KİTLİ'
        WHEN k.BasarisizDeneme >= 4       THEN 'YUKSEK RİSK'
        WHEN k.BasarisizDeneme >= 2       THEN 'ORTA RİSK'
        ELSE                                   'NORMAL'
    END AS RiskDurumu
FROM Kullanicilar k
LEFT JOIN GirisDenemeleri gd
       ON k.KullaniciID   = gd.KullaniciID
      AND gd.BasariliMi   = 0
      AND gd.DenemeZamani >= DATEADD(HOUR, -1, GETDATE())
GROUP BY k.KullaniciID, k.KullaniciAdi, k.KilitliMi, k.BasarisizDeneme;
GO

-- ------------------------------------------------------------
-- VIEW 4: vw_KaraListeIPler
-- Kara listedeki IP'lerin son aktiviteleri
-- ------------------------------------------------------------
CREATE VIEW vw_KaraListeIPler AS
SELECT
    ip.IPAdresi,
    ip.Ulke,
    ip.Sehir,
    ip.KaraListeTarih,
    ip.KaraListeNeden,
    COUNT(gd.DenemeID)  AS ToplamDeneme,
    MAX(gd.DenemeZamani) AS SonAktivite
FROM IPAdresleri ip
LEFT JOIN GirisDenemeleri gd ON ip.IPID = gd.IPID
WHERE ip.KaraListedeMi = 1
GROUP BY ip.IPID, ip.IPAdresi, ip.Ulke, ip.Sehir,
         ip.KaraListeTarih, ip.KaraListeNeden;
GO

-- ============================================================
--  F O N K S I Y O N L A R
-- ============================================================

-- ------------------------------------------------------------
-- FUNCTION 1: fn_IPRiskSkoru
-- Bir IP adresinin risk skorunu hesaplar (0-100)
-- ------------------------------------------------------------
CREATE FUNCTION fn_IPRiskSkoru (@IPID INT)
RETURNS INT
AS
BEGIN
    DECLARE @Skor           INT = 0;
    DECLARE @KaraListe      BIT;
    DECLARE @BasarisizSayisi INT;
    DECLARE @HedeflenenHesap INT;
    DECLARE @SonSaatDeneme  INT;

    -- Kara listede mi?
    SELECT @KaraListe = KaraListedeMi FROM IPAdresleri WHERE IPID = @IPID;
    IF @KaraListe = 1 SET @Skor = @Skor + 50;

    -- Son 1 saatteki başarısız deneme sayısı
    SELECT @SonSaatDeneme = COUNT(*)
    FROM   GirisDenemeleri
    WHERE  IPID         = @IPID
      AND  BasariliMi   = 0
      AND  DenemeZamani >= DATEADD(HOUR, -1, GETDATE());

    IF @SonSaatDeneme >= 10  SET @Skor = @Skor + 30;
    ELSE IF @SonSaatDeneme >= 5  SET @Skor = @Skor + 15;
    ELSE IF @SonSaatDeneme >= 2  SET @Skor = @Skor + 5;

    -- Kaç farklı hesabı hedefledi?
    SELECT @HedeflenenHesap = COUNT(DISTINCT KullaniciID)
    FROM   GirisDenemeleri
    WHERE  IPID = @IPID AND BasariliMi = 0;

    IF @HedeflenenHesap >= 5  SET @Skor = @Skor + 20;
    ELSE IF @HedeflenenHesap >= 2  SET @Skor = @Skor + 10;

    -- Maksimum 100
    IF @Skor > 100 SET @Skor = 100;

    RETURN @Skor;
END;
GO

-- ------------------------------------------------------------
-- FUNCTION 2: fn_KullaniciBruteForceVarMi
-- Belirli bir kullanıcıya brute force var mı? (1/0 döner)
-- ------------------------------------------------------------
CREATE FUNCTION fn_KullaniciBruteForceVarMi (
    @KullaniciID INT,
    @DakikaAraligi INT,
    @EsikDeger INT
)
RETURNS BIT
AS
BEGIN
    DECLARE @Sayac INT;

    SELECT @Sayac = COUNT(*)
    FROM   GirisDenemeleri
    WHERE  KullaniciID  = @KullaniciID
      AND  BasariliMi   = 0
      AND  DenemeZamani >= DATEADD(MINUTE, -@DakikaAraligi, GETDATE());

    IF @Sayac >= @EsikDeger RETURN 1;
    RETURN 0;
END;
GO

-- ============================================================
--  S T O R E D   P R O C E D U R E L A R
-- ============================================================

-- ------------------------------------------------------------
-- SP 1: sp_HesapKilitAc
-- Kilitli bir hesabı açar ve gerekli tabloları günceller
-- ------------------------------------------------------------
CREATE PROCEDURE sp_HesapKilitAc
    @KullaniciID INT,
    @AcanKisi    NVARCHAR(100) = 'ADMIN'
AS
BEGIN
    SET NOCOUNT ON;

    -- Kullanıcı var mı ve kilitli mi kontrol et
    IF NOT EXISTS (
        SELECT 1 FROM Kullanicilar
        WHERE KullaniciID = @KullaniciID AND KilitliMi = 1
    )
    BEGIN
        PRINT 'Hata: Kullanici bulunamadi veya kilitli degil.';
        RETURN;
    END

    BEGIN TRANSACTION;
    BEGIN TRY
        -- Kullanicilar tablosunu güncelle
        UPDATE Kullanicilar
        SET    KilitliMi       = 0,
               BasarisizDeneme = 0,
               SonGuncelleme   = GETDATE()
        WHERE  KullaniciID     = @KullaniciID;

        -- Aktif kilitlemeyi kapat
        UPDATE HesapKilitlemeler
        SET    AktifMi         = 0,
               KilitBitis      = GETDATE(),
               KilidiAcan      = @AcanKisi,
               KilitAcmaTarih  = GETDATE()
        WHERE  KullaniciID     = @KullaniciID
          AND  AktifMi         = 1;

        -- Denetim günlüğüne yaz
        INSERT INTO DenetimGunlugu
            (TabloAdi, KayitID, Islem, EskiDeger, YeniDeger, DegistireKisi)
        VALUES
            ('Kullanicilar', @KullaniciID, 'UPDATE',
             '{"KilitliMi":1}', '{"KilitliMi":0}', @AcanKisi);

        COMMIT TRANSACTION;
        PRINT 'Hesap kilidi basariyla acildi: KullaniciID = ' + CAST(@KullaniciID AS NVARCHAR);
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        PRINT 'Hata olustu: ' + ERROR_MESSAGE();
    END CATCH
END;
GO

-- ------------------------------------------------------------
-- SP 2: sp_IPKaraListeyeEkle
-- Bir IP adresini kara listeye ekler
-- ------------------------------------------------------------
CREATE PROCEDURE sp_IPKaraListeyeEkle
    @IPAdresi  NVARCHAR(45),
    @Neden     NVARCHAR(255),
    @YapanKisi NVARCHAR(100) = 'ADMIN'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @IPID INT;

    -- IP var mı?
    SELECT @IPID = IPID FROM IPAdresleri WHERE IPAdresi = @IPAdresi;

    IF @IPID IS NULL
    BEGIN
        PRINT 'Hata: IP adresi sistemde bulunamadi.';
        RETURN;
    END

    IF EXISTS (SELECT 1 FROM IPAdresleri WHERE IPID = @IPID AND KaraListedeMi = 1)
    BEGIN
        PRINT 'Bilgi: Bu IP zaten kara listede.';
        RETURN;
    END

    BEGIN TRANSACTION;
    BEGIN TRY
        UPDATE IPAdresleri
        SET    KaraListedeMi  = 1,
               KaraListeTarih = GETDATE(),
               KaraListeNeden = @Neden
        WHERE  IPID            = @IPID;

        INSERT INTO DenetimGunlugu
            (TabloAdi, KayitID, Islem, EskiDeger, YeniDeger, DegistireKisi)
        VALUES
            ('IPAdresleri', @IPID, 'UPDATE',
             '{"KaraListedeMi":0}', '{"KaraListedeMi":1,"Neden":"' + @Neden + '"}',
             @YapanKisi);

        COMMIT TRANSACTION;
        PRINT 'IP kara listeye eklendi: ' + @IPAdresi;
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        PRINT 'Hata: ' + ERROR_MESSAGE();
    END CATCH
END;
GO

-- ------------------------------------------------------------
-- SP 3: sp_BruteForceRaporu
-- Belirtilen tarih aralığında brute force raporu üretir
-- ------------------------------------------------------------
CREATE PROCEDURE sp_BruteForceRaporu
    @BaslangicTarih DATETIME2 = NULL,
    @BitisTarih     DATETIME2 = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Varsayılan: son 7 gün
    IF @BaslangicTarih IS NULL SET @BaslangicTarih = DATEADD(DAY, -7, GETDATE());
    IF @BitisTarih     IS NULL SET @BitisTarih     = GETDATE();

    -- 1. Genel Özet
    SELECT
        COUNT(*)                                        AS ToplamDeneme,
        SUM(CASE WHEN BasariliMi = 0 THEN 1 ELSE 0 END) AS BasarisizDeneme,
        SUM(CASE WHEN BasariliMi = 1 THEN 1 ELSE 0 END) AS BasariliGiris,
        COUNT(DISTINCT IPID)                            AS FarkliIPSayisi,
        COUNT(DISTINCT KullaniciID)                     AS HedeflenenKullanici
    FROM GirisDenemeleri
    WHERE DenemeZamani BETWEEN @BaslangicTarih AND @BitisTarih;

    -- 2. En çok saldıran IP'ler
    SELECT TOP 5
        ip.IPAdresi,
        ip.Ulke,
        ip.KaraListedeMi,
        COUNT(*)    AS DenemeAdedi,
        dbo.fn_IPRiskSkoru(ip.IPID) AS RiskSkoru
    FROM GirisDenemeleri gd
    INNER JOIN IPAdresleri ip ON gd.IPID = ip.IPID
    WHERE gd.BasariliMi   = 0
      AND gd.DenemeZamani BETWEEN @BaslangicTarih AND @BitisTarih
    GROUP BY ip.IPID, ip.IPAdresi, ip.Ulke, ip.KaraListedeMi
    ORDER BY DenemeAdedi DESC;

    -- 3. En çok hedef alınan hesaplar
    SELECT TOP 5
        k.KullaniciAdi,
        k.Email,
        k.KilitliMi,
        COUNT(gd.DenemeID) AS SaldiriAdedi
    FROM GirisDenemeleri gd
    INNER JOIN Kullanicilar k ON gd.KullaniciID = k.KullaniciID
    WHERE gd.BasariliMi   = 0
      AND gd.DenemeZamani BETWEEN @BaslangicTarih AND @BitisTarih
    GROUP BY k.KullaniciID, k.KullaniciAdi, k.Email, k.KilitliMi
    ORDER BY SaldiriAdedi DESC;
END;
GO

-- ============================================================
--  T R I G G E R L A R
-- ============================================================

-- ------------------------------------------------------------
-- TRIGGER 1: trg_OtomatikHesapKilit
-- Ardışık 5 başarısız girişte hesabı otomatik kilitler
-- ------------------------------------------------------------
CREATE TRIGGER trg_OtomatikHesapKilit
ON GirisDenemeleri
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @KullaniciID    INT;
    DECLARE @IPID           INT;
    DECLARE @BasarisizSayisi INT;

    -- Yeni eklenen başarısız denemeyi al
    SELECT @KullaniciID = KullaniciID,
           @IPID        = IPID
    FROM   inserted
    WHERE  BasariliMi   = 0;

    IF @KullaniciID IS NULL RETURN; -- bilinmeyen kullanıcı, atla

    -- Kullanıcının son 10 dakikadaki başarısız sayısını güncelle
    UPDATE Kullanicilar
    SET    BasarisizDeneme = BasarisizDeneme + 1,
           SonGuncelleme   = GETDATE()
    WHERE  KullaniciID     = @KullaniciID
      AND  BasariliMi      = 0  -- bu satır yanlış, sadece update yapıyoruz
      OR   KullaniciID     = @KullaniciID; -- düzeltilmiş

    -- Başarısız deneme sayısını kontrol et
    SELECT @BasarisizSayisi = BasarisizDeneme
    FROM   Kullanicilar
    WHERE  KullaniciID = @KullaniciID;

    -- 5 veya üzerinde ise kilitle
    IF @BasarisizSayisi >= 5 AND NOT EXISTS (
        SELECT 1 FROM Kullanicilar
        WHERE KullaniciID = @KullaniciID AND KilitliMi = 1
    )
    BEGIN
        -- Kullanıcıyı kilitle
        UPDATE Kullanicilar
        SET    KilitliMi     = 1,
               SonGuncelleme = GETDATE()
        WHERE  KullaniciID   = @KullaniciID;

        -- Kilitleme kaydı oluştur
        INSERT INTO HesapKilitlemeler
            (KullaniciID, KilitBaslangic, TetikleyenIPID, BasarisizSayisi, KilitNeden, AktifMi)
        VALUES
            (@KullaniciID, GETDATE(), @IPID, @BasarisizSayisi,
             'Ardisik ' + CAST(@BasarisizSayisi AS NVARCHAR) + ' basarisiz giris - otomatik kilit',
             1);

        -- Güvenlik uyarısı oluştur
        INSERT INTO GuvenlikUyarilari
            (UyariTipi, Ciddiyet, KullaniciID, IPID, Aciklama)
        VALUES
            ('BRUTE_FORCE', 'YUKSEK', @KullaniciID, @IPID,
             'Otomatik kilit: ' + CAST(@BasarisizSayisi AS NVARCHAR) +
             ' basarisiz giris denemesi tespit edildi.');

        -- Denetim günlüğüne yaz
        INSERT INTO DenetimGunlugu
            (TabloAdi, KayitID, Islem, EskiDeger, YeniDeger, DegistireKisi)
        VALUES
            ('Kullanicilar', @KullaniciID, 'UPDATE',
             '{"KilitliMi":0}', '{"KilitliMi":1}',
             'TRIGGER_OtomatikKilit');
    END
END;
GO

-- ------------------------------------------------------------
-- TRIGGER 2: trg_BasariliGiriste_SayaciSifirla
-- Başarılı girişte başarısız deneme sayacını sıfırlar
-- ------------------------------------------------------------
CREATE TRIGGER trg_BasariliGiriste_SayaciSifirla
ON GirisDenemeleri
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @KullaniciID INT;

    SELECT @KullaniciID = KullaniciID
    FROM   inserted
    WHERE  BasariliMi   = 1;

    IF @KullaniciID IS NULL RETURN;

    UPDATE Kullanicilar
    SET    BasarisizDeneme = 0,
           SonGirisTarih   = GETDATE(),
           SonGuncelleme   = GETDATE()
    WHERE  KullaniciID     = @KullaniciID;
END;
GO

-- ============================================================
-- TEST: View'ları çalıştır
-- ============================================================
SELECT * FROM vw_AktifKilitliHesaplar;
SELECT * FROM vw_KaraListeIPler;
SELECT * FROM vw_KullaniciBruteForceRisk;
SELECT * FROM vw_SonSaldiriOzeti;

-- Test: Fonksiyon
SELECT
    IPAdresi,
    dbo.fn_IPRiskSkoru(IPID) AS RiskSkoru
FROM IPAdresleri
ORDER BY RiskSkoru DESC;

-- Test: Stored Procedure
EXEC sp_BruteForceRaporu;
EXEC sp_HesapKilitAc @KullaniciID = 4, @AcanKisi = 'admin';
GO

PRINT '>> 03_View_SP_Trigger_Function tamamlandi.';
GO
