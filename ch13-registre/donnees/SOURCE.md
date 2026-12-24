# Données des travaux pratiques

Les fichiers de `olist.zip` proviennent de deux jeux de données publics d’Olist, distribués sur Kaggle :

- Brazilian E-Commerce Public Dataset by Olist : https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce
- Marketing Funnel by Olist : https://www.kaggle.com/datasets/olistbr/marketing-funnel-olist

Licence : CC BY-NC-SA 4.0 (attribution, pas d’utilisation commerciale, partage dans les mêmes conditions). Ces données ne sont **pas** couvertes par la licence MIT du dépôt.

Modification : une colonne `exercise_noise` a été ajoutée aux fichiers.

Pour les extraire, à partir du dossier `ch13-registre` :

```
unzip -o donnees/olist.zip -d donnees
```

Sous Windows (PowerShell) : `Expand-Archive donnees\olist.zip donnees -Force`
