/****************************************************************************************
CALCUL AUTOMATIQUE DU SALAIRE
BASE : GestionPresenceSecure
****************************************************************************************/

USE GestionPresenceSecure;


/****************************************************************************************
1 TABLE SALAIRE EMPLOYE
****************************************************************************************/

CREATE TABLE Salaires
(
    IdSalaire INT IDENTITY PRIMARY KEY,
    IdEmploye INT,
    SalaireBase DECIMAL(10,2),      -- salaire mensuel
    SalaireHoraire DECIMAL(10,2),   -- salaire par heure
    Prime DECIMAL(10,2) DEFAULT 0,
    DateDebut DATE DEFAULT GETDATE(),

    FOREIGN KEY (IdEmploye) REFERENCES Employes(IdEmploye)
);



/****************************************************************************************
2 TABLE ABSENCES
****************************************************************************************/

CREATE TABLE Absences
(
    IdAbsence INT IDENTITY PRIMARY KEY,
    IdEmploye INT,
    DateAbsence DATE,
    Motif NVARCHAR(200),

    FOREIGN KEY (IdEmploye) REFERENCES Employes(IdEmploye)
);



/****************************************************************************************
3 VUE HEURES TRAVAILLEES PAR JOUR
****************************************************************************************/

CREATE VIEW Vue_HeuresTravail_Jour
AS
SELECT

e.IdEmploye,
CAST(p.DateHeurePassage AS DATE) AS DateTravail,

MIN(CASE WHEN p.TypePassage='ENTREE'
    THEN p.DateHeurePassage END) AS HeureEntree,

MAX(CASE WHEN p.TypePassage='SORTIE'
    THEN p.DateHeurePassage END) AS HeureSortie,

DATEDIFF
(
MINUTE,
MIN(CASE WHEN p.TypePassage='ENTREE' THEN p.DateHeurePassage END),
MAX(CASE WHEN p.TypePassage='SORTIE' THEN p.DateHeurePassage END)
)/60.0 AS HeuresTravaillees

FROM Presences p
JOIN Employes e ON p.IdEmploye=e.IdEmploye

GROUP BY
e.IdEmploye,
CAST(p.DateHeurePassage AS DATE);



/****************************************************************************************
4 VUE HEURES SUPPLEMENTAIRES
****************************************************************************************/

CREATE VIEW Vue_HeuresSupp
AS
SELECT

IdEmploye,
DateTravail,
HeuresTravaillees,

CASE
WHEN HeuresTravaillees > 8
THEN HeuresTravaillees - 8
ELSE 0
END AS HeuresSupplementaires

FROM Vue_HeuresTravail_Jour;



/****************************************************************************************
5 VUE SALAIRE JOURNALIER
****************************************************************************************/

CREATE VIEW Vue_Salaire_Jour
AS
SELECT

h.IdEmploye,
h.DateTravail,
h.HeuresTravaillees,
hs.HeuresSupplementaires,

s.SalaireHoraire,

(h.HeuresTravaillees * s.SalaireHoraire) AS SalaireJour,

(hs.HeuresSupplementaires * s.SalaireHoraire * 1.5) AS PrimeHeuresSupp

FROM Vue_HeuresTravail_Jour h

JOIN Salaires s
ON h.IdEmploye = s.IdEmploye

LEFT JOIN Vue_HeuresSupp hs
ON h.IdEmploye = hs.IdEmploye
AND h.DateTravail = hs.DateTravail;



/****************************************************************************************
6 VUE SALAIRE MENSUEL
****************************************************************************************/

CREATE VIEW Vue_Salaire_Mensuel
AS
SELECT

e.IdEmploye,
e.Matricule,

YEAR(v.DateTravail) AS Annee,
MONTH(v.DateTravail) AS Mois,

SUM(v.SalaireJour) AS SalaireTravail,
SUM(v.PrimeHeuresSupp) AS PrimeHeuresSupp,

COUNT(a.IdAbsence) AS NombreAbsences,

SUM(v.SalaireJour) +
SUM(v.PrimeHeuresSupp) +
ISNULL(s.Prime,0) AS SalaireTotal

FROM Vue_Salaire_Jour v

JOIN Employes e
ON v.IdEmploye=e.IdEmploye

LEFT JOIN Absences a
ON v.IdEmploye=a.IdEmploye
AND MONTH(a.DateAbsence)=MONTH(v.DateTravail)

LEFT JOIN Salaires s
ON v.IdEmploye=s.IdEmploye

GROUP BY

e.IdEmploye,
e.Matricule,
YEAR(v.DateTravail),
MONTH(v.DateTravail),
s.Prime;



/****************************************************************************************
7 PROCEDURE GENERATION BULLETIN SALAIRE
****************************************************************************************/

CREATE PROCEDURE GenererSalaireMensuel
@Mois INT,
@Annee INT
AS
BEGIN

SELECT
Matricule,
SalaireTravail,
PrimeHeuresSupp,
NombreAbsences,
SalaireTotal

FROM Vue_Salaire_Mensuel

WHERE Mois=@Mois
AND Annee=@Annee

END;



/****************************************************************************************
8 EXEMPLES
****************************************************************************************/

-- salaire mensuel
EXEC GenererSalaireMensuel 3,2026;


-- salaire employé
SELECT *
FROM Vue_Salaire_Mensuel
WHERE Matricule='EMP001';


-- top salaires
SELECT TOP 10 *
FROM Vue_Salaire_Mensuel
ORDER BY SalaireTotal DESC;
