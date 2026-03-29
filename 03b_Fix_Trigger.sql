-- ============================================================
--  DÜZELTME: trg_OtomatikHesapKilit trigger'ı
-- ============================================================

USE BruteForceDB;
GO

-- Varsa sil
IF OBJECT_ID('trg_OtomatikHesapKilit', 'TR') IS NOT NULL
    DROP TRIGGER trg_OtomatikHesapKilit;
GO

-- Düzeltilmiş hali
CREATE TRIGGER trg_OtomatikHesapKilit
ON GirisDenemeleri
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @KullaniciID     INT;
    DECLARE @IPID            INT;
    DECLARE @BasarisizSayisi INT;

    -- Sadece başarısız denemeler için tetikle
    SELECT @KullaniciID = KullaniciID,
           @IPID        = IPID
    FROM   inserted
    WHERE  BasariliMi   = 0;

    -- Bilinmeyen kullanıcıysa atla
    IF @KullaniciID IS NULL RETURN;

    -- Başarısız sayacı artır
    UPDATE Kullanicilar
    SET    BasarisizDeneme = BasarisizDeneme + 1,
           SonGuncelleme   = GETDATE()
    WHERE  KullaniciID     = @KullaniciID;

    -- Güncel sayıyı al
    SELECT @BasarisizSayisi = BasarisizDeneme
    FROM   Kullanicilar
    WHERE  KullaniciID = @KullaniciID;

    -- 5 veya üzerinde ise kilitle (henüz kilitli değilse)
    IF @BasarisizSayisi >= 5
       AND NOT EXISTS (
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
            (KullaniciID, KilitBaslangic, TetikleyenIPID,
             BasarisizSayisi, KilitNeden, AktifMi)
        VALUES
            (@KullaniciID, GETDATE(), @IPID, @BasarisizSayisi,
             'Ardisik ' + CAST(@BasarisizSayisi AS NVARCHAR) +
             ' basarisiz giris - otomatik kilit', 1);

        -- Güvenlik uyarısı oluştur
        INSERT INTO GuvenlikUyarilari
            (UyariTipi, Ciddiyet, KullaniciID, IPID, Aciklama)
        VALUES
            ('BRUTE_FORCE', 'YUKSEK', @KullaniciID, @IPID,
             'Otomatik kilit: ' + CAST(@BasarisizSayisi AS NVARCHAR) +
             ' basarisiz giris denemesi tespit edildi.');

        -- Denetim günlüğü
        INSERT INTO DenetimGunlugu
            (TabloAdi, KayitID, Islem, EskiDeger, YeniDeger, DegistireKisi)
        VALUES
            ('Kullanicilar', @KullaniciID, 'UPDATE',
             '{"KilitliMi":0}', '{"KilitliMi":1}',
             'TRIGGER_OtomatikKilit');
    END
END;
GO

PRINT '>> Trigger duzeltildi ve olusturuldu.';
GO

-- ============================================================
-- TEST: Trigger'ı dene (yeni başarısız deneme ekle)
-- ============================================================

-- selin.kurt'a (ID=10) 5 başarısız deneme ekleyelim → otomatik kilitlenmeli
INSERT INTO GirisDenemeleri
    (KullaniciID, IPID, BasariliMi, BasarisizlikNeden, DenenenKulAdi)
VALUES (10, 4, 0, 'YANLIS_SIFRE', 'selin.kurt');

INSERT INTO GirisDenemeleri
    (KullaniciID, IPID, BasariliMi, BasarisizlikNeden, DenenenKulAdi)
VALUES (10, 4, 0, 'YANLIS_SIFRE', 'selin.kurt');

-- selin.kurt'un durumuna bak (kilitlenmiş olmalı)
SELECT KullaniciAdi, KilitliMi, BasarisizDeneme
FROM   Kullanicilar
WHERE  KullaniciID = 10;
GO
