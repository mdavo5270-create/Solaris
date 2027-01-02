import '../data/models/construction_models.dart';

String constructionResultMessage(
  ConstructionOperationResult result,
) => switch (result) {
  ConstructionOperationResult.success => 'Opération effectuée.',
  ConstructionOperationResult.insufficientFunds =>
    'Solde du Compte Business insuffisant.',
  ConstructionOperationResult.insufficientResources =>
    'Stock de ressources insuffisant.',
  ConstructionOperationResult.locked =>
    'Ce bâtiment est verrouillé. Livrez davantage de chantiers et atteignez la capitalisation requise.',
  ConstructionOperationResult.alreadyExists =>
    'Une société Construction existe déjà.',
  ConstructionOperationResult.noSlots =>
    'Aucun emplacement Business disponible.',
  ConstructionOperationResult.invalidInput => 'Vérifiez les données saisies.',
  ConstructionOperationResult.notFound =>
    'Élément introuvable ou société fermée.',
  ConstructionOperationResult.notReady =>
    'Le chantier n’est pas encore terminé.',
  ConstructionOperationResult.clockRollback =>
    'Horloge incohérente : rétablissez l’heure avant toute opération.',
};
