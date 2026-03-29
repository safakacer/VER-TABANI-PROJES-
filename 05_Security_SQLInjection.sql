-- ============================================================
--  BRUTE FORCE VE HESAP KİTLEME ANALİZ SİSTEMİ
--  05 - GÜVENLİK VE SQL INJECTION ÖNLEMİ
-- ============================================================

USE BruteForceDB;
GO

-- ============================================================
-- BÖLÜM 1: SQL INJECTION NEDİR? (Açıklama + Örnek)
-- ============================================================

/*
  SQL Injection: Kullanıcıdan alınan girdi doğrudan SQL sorgusuna
  eklenerek saldırganın kendi SQL kodunu çalıştırmasına izin verir.

  ÖRNEK ZARARLI GİRİŞ:
    Kullanıcı adı: admin'--
    Şifre:         (boş)

  OLUŞAN YANLIŞ SORGU:
    SELECT * FROM Kullanicilar
    WHERE KullaniciAdi = 'admin'--' AND SifreHash = ''
    → -- sonrası yorum olur, şifre kontrolü atlanır!
*/

-- ============================================================
-- BÖLÜM 2: YANLIŞ YÖNTEMler (YAPMA)
-- ============================================================

/*
-- YANLIŞ: String birleştirme ile dinamik sorgu (TEHLİKELİ)
DECLARE @KullaniciAdi NVARCHAR(50) = 'admin'' OR ''1''=''1';
DECLARE @SifreHash    NVARCHAR(256) = 'herhangi';

-- Bu sorgu SQL Injection'a açık!
DECLARE @SQL NVARCHAR(MAX);
SET @SQL = 'SELECT * FROM Kullanicilar WHERE KullaniciAdi = '''
           + @KullaniciAdi + ''' AND SifreHash = ''' + @SifreHash + '''';

-- Oluşan sorgu:
-- SELECT * FROM Kullanicilar WHERE KullaniciAdi = 'admin' OR '1'='1'
-- Bu TÜM kullanıcıları döndürür!
EXEC sp_executesql @SQL;
*/

-- ============================================================
-- BÖLÜM 3: DOĞRU YÖNTEM - Parameterized Query (SP ile)
-- ============================================================

-- Güvenli giriş doğrulama SP'si
CREATE PROCEDURE sp_GirisDogrula_Guvenli
    @KullaniciAdi NVARCHAR(50),
    @SifreHash    NVARCHAR(256),
    @IPAdresi     NVARCHAR(45)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @KullaniciID    INT;
    DECLARE @KilitliMi      BIT;
    DECLARE @AktifMi        BIT;
    DECLARE @IPID           INT;

    -- 1. Girdiyi temizle (boşluk temizleme)
    SET @KullaniciAdi = LTRIM(RTRIM(@KullaniciAdi));

    -- 2. IP adresini bul veya kaydet
    SELECT @IPID = IPID FROM IPAdresleri WHERE IPAdresi = @IPAdresi;

    IF @IPID IS NULL
    BEGIN
        INSERT INTO IPAdresleri (IPAdresi) VALUES (@IPAdresi);
        SET @IPID = SCOPE_IDENTITY();
    END

    -- 3. Kara listede mi kontrol et
    IF EXISTS (SELECT 1 FROM IPAdresleri WHERE IPID = @IPID AND KaraListedeMi = 1)
    BEGIN
        -- Başarısız denemeyi kaydet
        INSERT INTO GirisDenemeleri
            (KullaniciID, IPID, BasariliMi, BasarisizlikNeden, DenenenKulAdi)
        VALUES
            (NULL, @IPID, 0, 'KARA_LISTE_IP', @KullaniciAdi);

        SELECT 'ENGELLENDI' AS Sonuc, 'Bu IP kara listede.' AS Mesaj;
        RETURN;
    END

    -- 4. Kullanıcıyı PARAMETRE ile sorgula (injection yok)
    SELECT
        @KullaniciID = KullaniciID,
        @KilitliMi   = KilitliMi,
        @AktifMi     = AktifMi
    FROM Kullanicilar
    WHERE KullaniciAdi = @KullaniciAdi   -- parametre, string concat değil
      AND SifreHash    = @SifreHash;     -- parametre, string concat değil

    -- 5. Kullanıcı bulunamadı
    IF @KullaniciID IS NULL
    BEGIN
        INSERT INTO GirisDenemeleri
            (KullaniciID, IPID, BasariliMi, BasarisizlikNeden, DenenenKulAdi)
        VALUES (NULL, @IPID, 0, 'KULLANICI_YOK', @KullaniciAdi);

        SELECT 'BASARISIZ' AS Sonuc, 'Kullanici adi veya sifre hatali.' AS Mesaj;
        RETURN;
    END

    -- 6. Hesap kilitli mi?
    IF @KilitliMi = 1
    BEGIN
        INSERT INTO GirisDenemeleri
            (KullaniciID, IPID, BasariliMi, BasarisizlikNeden, DenenenKulAdi)
        VALUES (@KullaniciID, @IPID, 0, 'HESAP_KILITLI', @KullaniciAdi);

        SELECT 'KILITLI' AS Sonuc, 'Hesabiniz kilitlendi. Admin ile iletisime gecin.' AS Mesaj;
        RETURN;
    END

    -- 7. Hesap aktif değil mi?
    IF @AktifMi = 0
    BEGIN
        SELECT 'PASIF' AS Sonuc, 'Hesabiniz aktif degil.' AS Mesaj;
        RETURN;
    END

    -- 8. Başarılı giriş
    INSERT INTO GirisDenemeleri
        (KullaniciID, IPID, BasariliMi, DenenenKulAdi)
    VALUES (@KullaniciID, @IPID, 1, @KullaniciAdi);

    SELECT 'BASARILI' AS Sonuc, 'Giris basarili.' AS Mesaj;
END;
GO

-- ============================================================
-- BÖLÜM 4: GİRDİ DOĞRULAMA FONKSİYONU
-- Kullanıcı adında tehlikeli karakter var mı kontrol eder
-- ============================================================
CREATE FUNCTION fn_GirdiGuvenliMi (@Girdi NVARCHAR(500))
RETURNS BIT
AS
BEGIN
    -- SQL Injection için kullanılan tehlikeli karakterler
    IF @Girdi LIKE '%''%'     RETURN 0;  -- tek tırnak
    IF @Girdi LIKE '%--%'     RETURN 0;  -- yorum satırı
    IF @Girdi LIKE '%/*%'     RETURN 0;  -- blok yorum
    IF @Girdi LIKE '%xp\_%' ESCAPE '\'  RETURN 0;  -- xp_ sistem prosedürleri
    IF @Girdi LIKE '%EXEC%'   RETURN 0;  -- exec komutu
    IF @Girdi LIKE '%DROP%'   RETURN 0;  -- drop komutu
    IF @Girdi LIKE '%INSERT%' RETURN 0;  -- insert komutu
    IF @Girdi LIKE '%DELETE%' RETURN 0;  -- delete komutu
    IF @Girdi LIKE '%UPDATE%' RETURN 0;  -- update komutu
    IF @Girdi LIKE '%UNION%'  RETURN 0;  -- union saldırısı
    IF @Girdi LIKE '%SELECT%' RETURN 0;  -- select saldırısı
    RETURN 1;
END;
GO

-- ============================================================
-- BÖLÜM 5: EN AZ YETKİ PRENSİBİ (Least Privilege)
-- ============================================================

-- Uygulama için sadece okuma/yazma yetkisi olan kullanıcı oluştur
-- (Login yönetimi için SQL Server Authentication gerekir)

/*
-- Uygulama kullanıcısı (sadece gerekli tablolara erişim)
CREATE LOGIN BruteForceApp WITH PASSWORD = 'Guclu@Sifre123!';
CREATE USER  BruteForceApp FOR LOGIN BruteForceApp;

-- Sadece gerekli izinleri ver
GRANT SELECT, INSERT ON GirisDenemeleri  TO BruteForceApp;
GRANT SELECT, INSERT ON IPAdresleri      TO BruteForceApp;
GRANT SELECT          ON Kullanicilar    TO BruteForceApp;
GRANT EXECUTE         ON sp_GirisDogrula_Guvenli TO BruteForceApp;

-- Tehlikeli işlemler için YETKİ VERME
DENY  DELETE ON Kullanicilar             TO BruteForceApp;
DENY  DROP   TABLE                       TO BruteForceApp;
*/

-- ============================================================
-- BÖLÜM 6: TEST - Güvenli SP'yi çalıştır
-- ============================================================

-- Normal giriş denemesi
EXEC sp_GirisDogrula_Guvenli
    @KullaniciAdi = 'admin',
    @SifreHash    = 'A1B2C3D4E5F6789012345678901234567890HASH',
    @IPAdresi     = '192.168.1.100';

-- SQL Injection girişimi (güvenle engellenir)
EXEC sp_GirisDogrula_Guvenli
    @KullaniciAdi = 'admin''--',
    @SifreHash    = 'herhangi',
    @IPAdresi     = '185.220.101.45';

-- Girdi güvenlik kontrolü
SELECT
    dbo.fn_GirdiGuvenliMi('admin')          AS [Normal Girdi],
    dbo.fn_GirdiGuvenliMi('admin''--')      AS [SQL Injection Girisi],
    dbo.fn_GirdiGuvenliMi('1 UNION SELECT') AS [UNION Saldirisi],
    dbo.fn_GirdiGuvenliMi('DROP TABLE')     AS [DROP Komutu];
GO

PRINT '>> 05_Security_SQLInjection tamamlandi.';
GO
