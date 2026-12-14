[< Revenir à la page d'Accueil](../../readme.md)

# TD9

## Configuration du TD & lancement de _JupyterLab_

<details>
<Summary><b>Si vous êtes sur Windows (PC UGA ou PC perso)</b></Summary>

Ouvrez l'application "Anaconda Powershell Prompt" et lancez la commande suivante :

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force; $ScriptPath = Join-Path $env:TEMP "script.ps1" ; Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/thomaslvz/intro-python-student/refs/heads/main/setup/check-setup.ps1' -OutFile $ScriptPath; & $ScriptPath -BootstrapTD "09"
```

Vous devez voir un message du type :

> ```bash
> ==> Tout est en ordre !
> ```

suivi des instructions pour lancer jupyter lab : suivez ces instructions pour démarrer le TD.

</details>

<details>
<summary><b>Si vous êtes sur Mac ou Linux</b></summary>

Ouvrez un terminal et lancez :

```bash
script=$(mktemp) || exit 1
trap 'rm -f "$script"' EXIT

curl -fsSL "https://raw.githubusercontent.com/thomaslvz/intro-python-student/refs/heads/main/setup/check-setup.sh" -o "$script" &&
bash "$script" --bootstrap-td 09

```

<!-- alternative (non interactive?)
curl -fsSL "https://raw.githubusercontent.com/thomaslvz/intro-python-student/refs/heads/main/setup/check-setup.sh" | bash -s -- --bootstrap-td 09
 -->

Vous devez voir un message du type :

> ```bash
> ==> Tout est en ordre !
> ```

suivi des instructions pour lancer jupyter lab : suivez ces instructions pour démarrer le TD.

</details>

## Exercices

Ce dernier TD est un TD de révisions, en vue du contrôle continu n°2.

Vous pouvez **piocher dans les idées ci-dessous** pour réviser ce qui vous paraît le plus utile en fonction de votre ressenti.

⚠️ **IL NE FAUT PAS TOUT FAIRE !**

### Terminer les TD précédents

Certains exercices, optionnels ou non, n'ont pas pu pêtre traités en TD. C'est le moment de les explorer.

### Consulter la fiche de révision

Vous trouverez [ici](fiche_revision.md) la liste des compétences importantes abordées dans ce cours. Il ne s'agit pas de tout savoir faire "de tête". Il faut savoir rapidement mobiliser les supports de cours pour appliquer ces compétences sur des exemples simples.

### Réviser l'usage de `pandas`

- (Re)faire certains exercices des TD précédentrs
  - [TD 5](https://github.com/thomaslvz/intro-python-student/blob/main/td/05/readme.md) : exercice `04_titanic_data.ipynb`
  - [TD 6](https://github.com/thomaslvz/intro-python-student/blob/main/td/06/readme.md) : exercice `01_titanic_advanced.ipynb`
- Piocher dans les exercices en ligne (en anglais) ci-dessous pour revoir des compétences ciblées
  - sélection de colonne(s) : [ex 1](https://codingpractice.online/pandas/select-columns)
  - sélection de lignes avec du boolean indexing : [ex 1](https://codingpractice.online/pandas/filter-by-age), [ex 2](https://codingpractice.online/pandas/filter-multiple-conditions)
  - nettoyage des `str` : [ex 1](https://codingpractice.online/pandas/clean-messy-text-data)
  - aggrégation de données ([ex 1](https://codingpractice.online/pandas/group-by-department),[ex 2](https://codingpractice.online/pandas/multiple-aggregations-at-once))
  - nettoyage de données (_plus difficile_) : [ex 1](https://codingpractice.online/pandas/end-to-end-cleaning-pipeline)

### Réviser la visualisation de données (`matplotlib` et `Seaborn`)

- (Re)faire certains exercices des TD précédentrs
  - [TD7](https://github.com/thomaslvz/intro-python-student/blob/main/td/07/readme.md) : exercice `01_first_plots.ipynb`
  - [TD8](https://github.com/thomaslvz/intro-python-student/blob/main/td/08/readme.md) : exercice `02_regression_basics.ipynb`
- Faire l'exercice d'autoentrainement ci-dessous (également présent à la fin de l'exercice 1 du TD7)

    <details>
    <summary>Autoentrainement Visualisation de données</summary>

  > Pour cet exercice, vous avez besoin d'une feuille et d'un stylo.

  Sans regarder le cours, pour chacune des situations ci-dessous :
  1. Décrire la situation (ex: "une variable catégorielle", "deux variables numériques non ordonnées", etc.)
  2. Nommer la visualisation adéquate : `scatterplot`, `barplot`, `lineplot`, etc.
  3. Représenter visuelement le graphique adapté sur une feuille
  4. Deviner la syntaxe de tracé avec pandas

    <br>

  | Situation A                                                                                              | Situation B                                                                          | Situation C                                                                                      |
  | -------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------ |
  | ![](https://github.com/holtzy/data_to_viz/blob/master/img/table/OneNumOneCatOneObsPerGroup.png?raw=true) | ![](https://github.com/holtzy/data_to_viz/blob/master/img/table/OneNum.png?raw=true) | ![](https://raw.githubusercontent.com/holtzy/data_to_viz/refs/heads/master/img/table/TwoNum.png) |

  | Situation D                                                                          | Situation E                                                                                 |
  | ------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------- |
  | ![](https://github.com/holtzy/data_to_viz/blob/master/img/table/OneCat.png?raw=true) | ![](https://github.com/holtzy/data_to_viz/blob/master/img/table/TwoNumOrdered.png?raw=true) |

  Solution de l'exercice : cf. [cours n°7](https://thomaslvz.github.io/intro-python-student/slides/07_Dataviz#/data-visualization-avec-pandas)

    </details>

### Un exercice de synthèse

Voici un exercice de synthèse où vous êtes moins guidé.e que d'habitude. Suivez les consignes dans l'ordre.

1. Ouvrir _JupyterLab_ et créer un notebook `exercice_synthèse.ipynb` dans le dossier du TD n°9
2. En utilisant une cellule markdown, insérer un titre de votre choix à ce notebook dans la première cellule.
3. Créer une deuxième cellule Markdown et y inclure le texte suivant, puis exécuter la cellule :
   ```md
   On remplit ce Notebook en suivant les [consignes](https://github.com/thomaslvz/intro-python-student/blob/main/td/09/readme.md)
   ```
4. Importez `numpy`, `pandas`, `matplotlib.pyplot`, et `seaborn` de la manière vue en classe
5. Exécutez ensuite le code suivant dans une cellule pour obtenir le DataFrame de travail :
   ```python
   df = sns.load_dataset('tips')
   ```
   Ce DataFrame contient des données issues d'un restaurant : chaque ligne correspond à un ticket client, avec le montant total de l'addition, le montant du pourboire (`tip`), et des infos sur la personne qui a payé ainsi que la table facturée.
6. Dans la suite du notebook, créer autant de cellules de code ou de texte markdown que nécessaire, afin de documenter une analyse de données. Cette analyse de données répondra aux questions suivantes :
   1. _Combien de transactions sont étudiées ?_
   2. _Y a-t-il des données manquantes dans ce jeu de données ? Si oui, les enlever._
   3. _Quel est le montant moyen de l'addition pour ces tables ?_
   4. _Quel est le montant total de pourboires sur toutes ces tables ?_
   5. _Combien y a-t-il de tables ayant donné strictement plus de 3€ de pourboire ? entre 3 et 4€ inclus ?_
   6. _Afficher les tables ayant donnné plus de 6€ de pourboire._
   7. _Comment visualiser la répartition des pourboires de l'ensemble des tables ?_
   8. _Si on ne regarde que les repas du dimanche (day `Sun`), quel est le montant total de pourboires ?_
   9. _Y a-t-il plus de fumeurs ou de non fumeurs ?_
   10. _Quel est le Chiffre d'Affaires total facturé lors des repas du soir ? lors des repas du matin ?_
   11. _Représenter cette dernière réponse sur un graphique adapté._
   12. _Peut on observer une relation entre le montant de l'addition et le montant du pourboire ? Si oui, proposer un modèle adapté._
