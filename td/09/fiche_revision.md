# Fiche d’autorévision — Python et analyse de données

**Périmètre :** compétences présentes dans les 8 séances de cours.

**Mode d’emploi :** pour chaque ligne, se demander « Est-ce que je sais trouver comment faire ? ».

## Python — connaissances de base

### Environnement et notebooks

- [ ] Créer et utiliser un notebook Python (`.ipynb`) — **Séance 1**
- [ ] Distinguer une cellule de code et une cellule Markdown — **Séance 1**
- [ ] Exécuter une cellule et afficher son résultat — **Séance 1**
- [ ] Créer, supprimer et changer le type d’une cellule dans un notebook — **Séance 1**

### Types `int`, `float`, `str` et `bool`

- [ ] Vérifier le type d’une variable — **Séance 2**
- [ ] Reconnaître les types `int`, `float`, `str` et `bool` — **Séance 2**
- [ ] Convertir une valeur d’un type vers un autre — **Séance 2**
- [ ] Effectuer des opérations et des comparaisons entre valeurs — **Séance 2**
- [ ] Dans un `str`, accéder à un caractère par son index — **Séance 2**
- [ ] Dans un `str`, extraire une sous-chaîne avec le slicing — **Séance 2**
- [ ] Insérer des variables dans une chaîne avec une f-string — **Séance 2**

### Listes et dictionnaires

- [ ] Accéder à un élément à partir de son index (liste) ou de sa clé (dictionnaire) — **Séance 2**
- [ ] Ajouter, supprimer, modifier un élément — **Séance 2**
- [ ] Extraire une sous-liste avec le slicing — **Séance 2**

### Fonctions

- [ ] Définir une fonction — **Séance 3**
- [ ] Renvoyer un résultat avec `return` — **Séance 3**
- [ ] Renvoyer plusieurs résultats — **Séance 3**
- [ ] Appeler une fonction — **Séance 3**

### Conditions et boucles

- [ ] Écrire une structure conditionnelle avec `if`/`elif`/`else` — **Séance 3**
- [ ] Parcourir les éléments d’une liste avec une boucle `for` — **Séance 3**
- [ ] Parcourir une liste en récupérant à la fois l’index et la valeur — **Séance 3**
- [ ] Parcourir simultanément les clés et les valeurs d’un dictionnaire — **Séance 3**
- [ ] Répéter un traitement un nombre défini de fois avec `range()` — **Séance 3**

## NumPy

- [ ] Créer un array — **Séance 4**
- [ ] Récupérer les attributs de base d'un array — **Séance 4**
- [ ] Sélectionner une cellule dans un array à deux dimensions — **Séance 4**
- [ ] Sélectionner une portion de ligne ou une ligne entière — **Séance 4**
- [ ] Sélectionner une portion de colonne ou une colonne entière — **Séance 4**
- [ ] Modifier une ou plusieurs valeurs d’un array par réaffectation — **Séance 4**
- [ ] Appliquer des fonctions mathématiques à un array (à tous, ou le long d'un `axis`) — **Séance 4**
- [ ] Construire un masque booléen à partir d’une condition (ou de plusieurs, avec `&`/`~`/`|`) — **Séance 5**
- [ ] Sélectionner ou modifier les valeurs d’un array à l’aide d’un masque booléen — **Séance 5**

## pandas

### Manipulations de base

- [ ] Créer une `Series` à partir d’une liste de valeurs et d’index, ou à partir d’un dictionnaire — **Séance 5**
- [ ] Créer un `DataFrame` à partir d'un dictionnaire de `Series` ou à partir d'un fichier CSV — **Séance 5**
- [ ] Explorer rapidement un `DataFrame` — **Séance 4**
- [ ] Consulter les index des lignes et les noms des colonnes — **Séance 5**
- [ ] Réindexer les lignes d'un `DataFrame` — **Séance 5**
- [ ] Sélectionner une colonne ou plusieurs colonnes — **Séance 5**
- [ ] Sélectionner une ou plusieurs lignes — **Séance 5**
- [ ] Sélectionner simultanément des lignes et des colonnes — **Séance 5**
- [ ] Filtrer les lignes avec une condition booléenne — **Séance 5**
- [ ] Créer une nouvelle colonne — **Séance 5**

### Nettoyage

- [ ] Modifier certaines valeurs d’un `DataFrame` — **Séance 5**
- [ ] Repérer et gérer les valeurs manquantes — **Séance 6**
- [ ] Convertir le type d’une colonne — **Séance 6**
- [ ] Nettoyer les chaînes de caractères d'une colonne — **Séance 6**
- [ ] Supprimer les lignes dupliquées — **Séance 6**

### Tri, regroupement et agrégation

- [ ] Trier un `DataFrame` selon les valeurs d’une colonne ou selon l'index des lignes — **Séance 6**
- [ ] Regrouper les lignes avec `groupby` et appliquer une fonction mathématique — **Séance 6**

## Dataviz

### Avec pandas et matplotlib

> Pour les compétences suivantes, il faut aussi savoir choisir le type de graphique adapté à la nature des données.

- [ ] Tracer un histogramme ou un boxplot — **Séance 7**
- [ ] Tracer un nuage de points à partir de deux colonnes numériques — **Séance 7**
- [ ] Tracer un diagramme en bâtons — **Séance 7**
- [ ] Tracer une courbe — **Séance 7**
- [ ] Tracer une fonction mathématique en préparant les valeurs avec NumPy — **Séance 7**

### Graphiques avancés (matplotlib)

- [ ] Superposer plusieurs courbes sur une même figure — **Séance 7**
- [ ] Personnaliser le titre du graphique, les axes et la légende avec matplotlib — **Séance 7**

## Optimisation avec `SciPy`

- [ ] Définir une fonction objectif à minimiser — **Séance 8**
- [ ] Résoudre un problème d’optimisation libre — **Séance 8**
- [ ] Résoudre un problème d’optimisation sous contrainte — **Séance 8**
- [ ] Récupérer les résultats d'un problème d'optimisation (coordonnées du point optimal et valeur du minimum) — **Séance 8**

## Régression linéaire avec `statsmodels`

- [ ] Estimer une régression linéaire simple avec OLS — **Séance 8**
- [ ] Récupérer et interpréter le coefficient de détermination $R^2$ — **Séance 8**
- [ ] Récupérer l’ordonnée à l’origine et la pente — **Séance 8**
- [ ] Produire des prédictions avec un modèle estimé — **Séance 8**
