public with sharing class PurchaseTriggerHandler {

    /**
     * Calculate TotalItems and GrandTotal for Purchase records
     * based on related Purchase Lines
     * @param purchaseIds - Set of Purchase Ids to recalculate
     */
    public static void calculatePurchaseTotals(Set<Id> purchaseIds) {
        try {
            // Instead of AggregateResult, we use regular SOQL and calculations in Apex
            List<PurchaseLine__c> purchaseLines = [
                    SELECT
                            PurchaseId__c,
                            Amount__c,
                            UnitCost__c
                    FROM PurchaseLine__c
                    WHERE PurchaseId__c IN :purchaseIds
            ];

            // Manually grouping
            Map<Id, PurchaseTotals> totalsMap = new Map<Id, PurchaseTotals>();

            // Initialize for all Purchase
            for (Id purchaseId : purchaseIds) {
                totalsMap.put(purchaseId, new PurchaseTotals());
            }

            // Sum
            for (PurchaseLine__c line : purchaseLines) {
                PurchaseTotals totals = totalsMap.get(line.PurchaseId__c);
                totals.totalItems += line.Amount__c != null ? line.Amount__c : 0;
                totals.grandTotal += (line.Amount__c != null ? line.Amount__c : 0) *
                        (line.UnitCost__c != null ? line.UnitCost__c : 0);
            }

            // Prepare updates
            List<Purchase__c> purchasesToUpdate = new List<Purchase__c>();

            for (Id purchaseId : totalsMap.keySet()) {
                PurchaseTotals totals = totalsMap.get(purchaseId);

                purchasesToUpdate.add(new Purchase__c(
                        Id = purchaseId,
                        TotalItems__c = totals.totalItems,
                        GrandTotal__c = totals.grandTotal
                ));
            }

            // Update
            if (!purchasesToUpdate.isEmpty()) {
                update purchasesToUpdate;
            }

        } catch (Exception e) {
            System.debug('Error in calculatePurchaseTotals: ' + e.getMessage());
            throw e;
        }
    }

// Auxiliary Class
    private class PurchaseTotals {
        public Decimal totalItems = 0;
        public Decimal grandTotal = 0;
    }
}