trigger PurchaseTrigger on PurchaseLine__c (after insert, after update, after delete, after undelete) {

    Set<Id> purchaseIds = new Set<Id>();

    // Собираем ID Purchase из контекста триггера
    if (Trigger.isInsert || Trigger.isUpdate || Trigger.isUndelete) {
        for (PurchaseLine__c line : Trigger.new) {
            if (line.PurchaseId__c != null) {
                purchaseIds.add(line.PurchaseId__c);
            }
        }
    }

    if (Trigger.isDelete) {
        for (PurchaseLine__c line : Trigger.old) {
            if (line.PurchaseId__c != null) {
                purchaseIds.add(line.PurchaseId__c);
            }
        }
    }

    // Вызываем handler для пересчёта
    if (!purchaseIds.isEmpty()) {
        PurchaseTriggerHandler.calculatePurchaseTotals(purchaseIds);
    }
}