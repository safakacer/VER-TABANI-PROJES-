-- ============================================================
--  BRUTE FORCE VE HESAP KİTLEME ANALİZ SİSTEMİ
--  01 - DDL: Veritabanı ve Tablo Tanımları
--  Veritabanı: SQL Server Express
-- ============================================================

USE master;
GO

-- Varsa sil, sıfırdan oluştur
IF EXISTS (SELECT name FROM sys.databases WHERE name = 'BruteForceDB')
BEGIN
    ALTER DATABASE BruteForceDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE BruteForceDB;
END
GO

CREATE DATABASE BruteForceDB COLLATE Turkish_CI_AS;
GO

USE BruteForceDB;
GO

-- ============================================================
-- TABLO 1: Kullanicilar
-- Sisteme kayıtlı kullanıcı hesapları
-- ============================================================
CREATE TABLE Kullanicilar (
    KullaniciID       INT          IDENTITY(1,1) NOT NULL,
    KullaniciAdi      NVARCHAR(50)               NOT NULL,
    Email             NVARCHAR(100)              NOT NULL,
    SifreHash         NVARCHAR(256)              NOT NULL,
    SifreTuzu         NVARCHAR(64)               NOT NULL,
    AdSoyad           NVARCHAR(100)              NULL,
    AktifMi           BIT                        NOT NULL DEFAULT 1,
    KilitliMi         BIT                        NOT NULL DEFAULT 0,
    BasarisizDeneme   INT                        NOT NULL DEFAULT 0,
    OlusturmaTarih    DATETIME2                  NOT NULL DEFAULT GETDATE(),
    SonGuncelleme     DATETIME2                  NULL,
    SonGirisTarih     DATETIME2                  NULL,

    CONSTRAINT PK_Kullanicilar             PRIMARY KEY (KullaniciID),
    CONSTRAINT UQ_Kullanicilar_Adi         UNIQUE      (KullaniciAdi),
    CONSTRAINT UQ_Kullanicilar_Email       UNIQUE      (Email),
    CONSTRAINT CK_Kullanicilar_Deneme      CHECK       (BasarisizDeneme >= 0),
    CONSTRAINT CK_Kullanicilar_Email       CHECK       (Email LIKE '%@%.%')
);
GO

-- ============================================================
-- TABLO 2: IPAdresleri
-- Giriş denemelerinde kullanılan IP adresleri
-- ============================================================
CREATE TABLE IPAdresleri (
    IPID              INT          IDENTITY(1,1) NOT NULL,
    IPAdresi          NVARCHAR(45)               NOT NULL,
    Ulke              NVARCHAR(60)               NULL,
    Sehir             NVARCHAR(60)               NULL,
    KaraListedeMi     BIT                        NOT NULL DEFAULT 0,
    KaraListeTarih    DATETIME2                  NULL,
    KaraListeNeden    NVARCHAR(255)              NULL,
    IlkGorulenTarih   DATETIME2                  NOT NULL DEFAULT GETDATE(),
    SonGorulenTarih   DATETIME2                  NULL,

    CONSTRAINT PK_IPAdresleri              PRIMARY KEY (IPID),
    CONSTRAINT UQ_IPAdresleri_IP           UNIQUE      (IPAdresi),
    CONSTRAINT CK_IPAdresleri_KaraListe    CHECK       (KaraListedeMi = 0 OR KaraListeTarih IS NOT NULL)
);
GO

-- ============================================================
-- TABLO 3: GirisDenemeleri
-- Her giriş denemesinin detaylı kaydı
-- ============================================================
CREATE TABLE GirisDenemeleri (
    DenemeID          INT          IDENTITY(1,1) NOT NULL,
    KullaniciID       INT                        NULL,   -- bilinmeyen kullanıcı için NULL
    IPID              INT                        NOT NULL,
    DenemeZamani      DATETIME2                  NOT NULL DEFAULT GETDATE(),
    BasariliMi        BIT                        NOT NULL DEFAULT 0,
    BasarisizlikNeden NVARCHAR(100)              NULL,   -- 'YANLIS_SIFRE','KULLANICI_YOK','HESAP_KILITLI'
    DenenenKulAdi     NVARCHAR(50)               NULL,
    UserAgent         NVARCHAR(500)              NULL,
    OturumID          NVARCHAR(100)              NULL,

    CONSTRAINT PK_GirisDenemeleri          PRIMARY KEY (DenemeID),
    CONSTRAINT FK_GirisDenemeler_Kullanici FOREIGN KEY (KullaniciID)
        REFERENCES Kullanicilar(KullaniciID) ON DELETE SET NULL,
    CONSTRAINT FK_GirisDenemeler_IP        FOREIGN KEY (IPID)
        REFERENCES IPAdresleri(IPID)         ON DELETE CASCADE,
    CONSTRAINT CK_GirisDenemeler_Neden     CHECK
        (BasariliMi = 1 OR BasarisizlikNeden IS NOT NULL)
);
GO

-- ============================================================
-- TABLO 4: HesapKilitlemeler
-- Hesap kilitleme olaylarının kaydı
-- ============================================================
CREATE TABLE HesapKilitlemeler (
    KilitID           INT          IDENTITY(1,1) NOT NULL,
    KullaniciID       INT                        NOT NULL,
    KilitBaslangic    DATETIME2                  NOT NULL DEFAULT GETDATE(),
    KilitBitis        DATETIME2                  NULL,   -- NULL = hâlâ kilitli
    TetikleyenIPID    INT                        NULL,
    BasarisizSayisi   INT                        NOT NULL DEFAULT 0,
    KilitNeden        NVARCHAR(255)              NULL,
    AktifMi           BIT                        NOT NULL DEFAULT 1,
    KilidiAcan        NVARCHAR(50)               NULL,   -- 'OTOMATIK','ADMIN','KULLANICI'
    KilitAcmaTarih    DATETIME2                  NULL,

    CONSTRAINT PK_HesapKilitlemeler        PRIMARY KEY (KilitID),
    CONSTRAINT FK_HesapKilit_Kullanici     FOREIGN KEY (KullaniciID)
        REFERENCES Kullanicilar(KullaniciID) ON DELETE CASCADE,
    CONSTRAINT FK_HesapKilit_IP            FOREIGN KEY (TetikleyenIPID)
        REFERENCES IPAdresleri(IPID)         ON DELETE SET NULL,
    CONSTRAINT CK_HesapKilit_Tarih         CHECK
        (KilitBitis IS NULL OR KilitBitis > KilitBaslangic),
    CONSTRAINT CK_HesapKilit_Sayisi        CHECK       (BasarisizSayisi >= 0)
);
GO

-- ============================================================
-- TABLO 5: GuvenlikUyarilari
-- Şüpheli aktivite uyarıları
-- ============================================================
CREATE TABLE GuvenlikUyarilari (
    UyariID           INT          IDENTITY(1,1) NOT NULL,
    UyariTipi         NVARCHAR(50)               NOT NULL,
    Ciddiyet          NVARCHAR(10)               NOT NULL,
    KullaniciID       INT                        NULL,
    IPID              INT                        NULL,
    UyariZamani       DATETIME2                  NOT NULL DEFAULT GETDATE(),
    Aciklama          NVARCHAR(1000)             NULL,
    CozulduMu         BIT                        NOT NULL DEFAULT 0,
    CozulmeTarih      DATETIME2                  NULL,
    CozumNotu         NVARCHAR(500)              NULL,

    CONSTRAINT PK_GuvenlikUyarilari        PRIMARY KEY (UyariID),
    CONSTRAINT FK_GuvUyari_Kullanici       FOREIGN KEY (KullaniciID)
        REFERENCES Kullanicilar(KullaniciID) ON DELETE SET NULL,
    CONSTRAINT FK_GuvUyari_IP              FOREIGN KEY (IPID)
        REFERENCES IPAdresleri(IPID)         ON DELETE SET NULL,
    CONSTRAINT CK_GuvUyari_Ciddiyet        CHECK
        (Ciddiyet IN ('DUSUK','ORTA','YUKSEK','KRITIK')),
    CONSTRAINT CK_GuvUyari_Tip             CHECK
        (UyariTipi IN ('BRUTE_FORCE','SIFRE_SPREYI','IMKANSIZ_SEYAHAT','COKLU_IP','KULLANICI_YOK','DIGER'))
);
GO

-- ============================================================
-- TABLO 6: DenetimGunlugu
-- Sistemdeki tüm kritik değişikliklerin logu
-- ============================================================
CREATE TABLE DenetimGunlugu (
    LogID             INT          IDENTITY(1,1) NOT NULL,
    TabloAdi          NVARCHAR(100)              NOT NULL,
    KayitID           INT                        NOT NULL,
    Islem             NVARCHAR(10)               NOT NULL,  -- 'INSERT','UPDATE','DELETE'
    EskiDeger         NVARCHAR(MAX)              NULL,
    YeniDeger         NVARCHAR(MAX)              NULL,
    DegistireKisi     NVARCHAR(100)              NULL,
    DegistirmeTarih   DATETIME2                  NOT NULL DEFAULT GETDATE(),
    IPAdresi          NVARCHAR(45)               NULL,

    CONSTRAINT PK_DenetimGunlugu           PRIMARY KEY (LogID),
    CONSTRAINT CK_DenetimGunlugu_Islem     CHECK
        (Islem IN ('INSERT','UPDATE','DELETE'))
);
GO

-- ============================================================
-- INDEX'LER (performans için)
-- ============================================================
CREATE INDEX IX_GirisDenemesi_IP_Zaman
    ON GirisDenemeleri(IPID, DenemeZamani DESC);

CREATE INDEX IX_GirisDenemesi_Kullanici_Zaman
    ON GirisDenemeleri(KullaniciID, DenemeZamani DESC);

CREATE INDEX IX_GirisDenemesi_Basarili
    ON GirisDenemeleri(BasariliMi, DenemeZamani DESC);

CREATE INDEX IX_HesapKilit_Aktif
    ON HesapKilitlemeler(KullaniciID, AktifMi);

CREATE INDEX IX_GuvUyari_Cozulmemis
    ON GuvenlikUyarilari(CozulduMu, Ciddiyet, UyariZamani DESC);

CREATE INDEX IX_IP_KaraListe
    ON IPAdresleri(KaraListedeMi, IPAdresi);
GO

-- ============================================================
-- DOĞRULAMA
-- ============================================================
SELECT TABLE_NAME AS [Oluşturulan Tablolar]
FROM   INFORMATION_SCHEMA.TABLES
WHERE  TABLE_CATALOG = 'BruteForceDB'
ORDER  BY TABLE_NAME;
GO

PRINT '>> 01_DDL tamamlandi: Veritabani ve tablolar olusturuldu.';
GO
