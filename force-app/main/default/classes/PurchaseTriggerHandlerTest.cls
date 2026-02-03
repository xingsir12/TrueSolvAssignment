@IsTest
private class PurchaseTriggerHandlerTest {

    @TestSetup
    static void setup() {
        // Create Account
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        // Create Items for Purchase Lines
        List<Item__c> items = new List<Item__c>{
                new Item__c(
                        Name = 'Item 1',
                        Description__c = 'Test Item 1',
                        Type__c = 'Electronics',
                        Family__c = 'Premium',
                        Price__c = 10.00,
                        Image__c = 'https://example.com/item1.jpg'
                ),
                new Item__c(
                        Name = 'Item 2',
                        Description__c = 'Test Item 2',
                        Type__c = 'Electronics',
                        Family__c = 'Standard',
                        Price__c = 5.00,
                        Image__c = 'https://example.com/item2.jpg'
                )
        };
        insert items;
    }

    @IsTest
    static void testCalculatePurchaseTotals_basic() {
        // === Arrange ===
        Account acc = [SELECT Id FROM Account LIMIT 1];
        List<Item__c> items = [SELECT Id, Price__c FROM Item__c LIMIT 2];

        // Purchase
        Purchase__c purchase = new Purchase__c(
                ClientId__c = acc.Id
        );
        insert purchase;

        // Purchase Lines with valid ItemId__c
        List<PurchaseLine__c> lines = new List<PurchaseLine__c>{
                new PurchaseLine__c(
                        PurchaseId__c = purchase.Id,
                        ItemId__c = items[0].Id,
                        Amount__c = 2,
                        UnitCost__c = items[0].Price__c
                ),
                new PurchaseLine__c(
                        PurchaseId__c = purchase.Id,
                        ItemId__c = items[1].Id,
                        Amount__c = 3,
                        UnitCost__c = items[1].Price__c
                )
        };
        insert lines;

        // === Act ===
        Test.startTest();
        PurchaseTriggerHandler.calculatePurchaseTotals(
                new Set<Id>{ purchase.Id }
        );
        Test.stopTest();

        // === Assert ===
        Purchase__c updatedPurchase = [
                SELECT TotalItems__c, GrandTotal__c
                FROM Purchase__c
                WHERE Id = :purchase.Id
        ];

        System.assertEquals(
                5,
                updatedPurchase.TotalItems__c,
                'TotalItems should be sum of Amount__c'
        );

        Decimal expectedTotal = (2 * items[0].Price__c) + (3 * items[1].Price__c);
        System.assertEquals(
                expectedTotal,
                updatedPurchase.GrandTotal__c,
                'GrandTotal should be calculated correctly'
        );
    }

    @IsTest
    static void testCalculatePurchaseTotals_noLines() {
        // === Arrange ===
        Account acc = new Account(Name = 'Empty Purchase Account');
        insert acc;

        Purchase__c purchase = new Purchase__c(
                ClientId__c = acc.Id
        );
        insert purchase;

        // === Act ===
        Test.startTest();
        PurchaseTriggerHandler.calculatePurchaseTotals(
                new Set<Id>{ purchase.Id }
        );
        Test.stopTest();

        // === Assert ===
        Purchase__c updatedPurchase = [
                SELECT TotalItems__c, GrandTotal__c
                FROM Purchase__c
                WHERE Id = :purchase.Id
        ];

        System.assertEquals(
                0,
                updatedPurchase.TotalItems__c,
                'TotalItems should be 0 when no Purchase Lines'
        );

        System.assertEquals(
                0,
                updatedPurchase.GrandTotal__c,
                'GrandTotal should be 0 when no Purchase Lines'
        );
    }

    @IsTest
    static void testCalculatePurchaseTotals_bulk() {
        // === Arrange ===
        Account acc = new Account(Name = 'Bulk Account');
        insert acc;

        List<Item__c> items = [SELECT Id, Price__c FROM Item__c LIMIT 2];

        List<Purchase__c> purchases = new List<Purchase__c>{
                new Purchase__c(ClientId__c = acc.Id),
                new Purchase__c(ClientId__c = acc.Id)
        };
        insert purchases;

        List<PurchaseLine__c> lines = new List<PurchaseLine__c>{
                new PurchaseLine__c(
                        PurchaseId__c = purchases[0].Id,
                        ItemId__c = items[0].Id,
                        Amount__c = 1,
                        UnitCost__c = items[0].Price__c
                ),
                new PurchaseLine__c(
                        PurchaseId__c = purchases[1].Id,
                        ItemId__c = items[1].Id,
                        Amount__c = 4,
                        UnitCost__c = items[1].Price__c
                )
        };
        insert lines;

        Set<Id> purchaseIds = new Set<Id>{
                purchases[0].Id,
                purchases[1].Id
        };

        // === Act ===
        Test.startTest();
        PurchaseTriggerHandler.calculatePurchaseTotals(purchaseIds);
        Test.stopTest();

        // === Assert ===
        Map<Id, Purchase__c> results = new Map<Id, Purchase__c>(
        [
                SELECT TotalItems__c, GrandTotal__c
                FROM Purchase__c
                WHERE Id IN :purchaseIds
        ]
        );

        System.assertEquals(1, results.get(purchases[0].Id).TotalItems__c);
        System.assertEquals(items[0].Price__c, results.get(purchases[0].Id).GrandTotal__c);

        System.assertEquals(4, results.get(purchases[1].Id).TotalItems__c);
        System.assertEquals(4 * items[1].Price__c, results.get(purchases[1].Id).GrandTotal__c);
    }

    @IsTest
    static void testCalculatePurchaseTotals_nullValues() {
        // === Arrange ===
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Item__c item = [SELECT Id FROM Item__c LIMIT 1];

        Purchase__c purchase = new Purchase__c(
                ClientId__c = acc.Id
        );
        insert purchase;

        // Purchase Line with null values
        PurchaseLine__c line = new PurchaseLine__c(
                PurchaseId__c = purchase.Id,
                ItemId__c = item.Id,
                Amount__c = null,
                UnitCost__c = null
        );
        insert line;

        // === Act ===
        Test.startTest();
        PurchaseTriggerHandler.calculatePurchaseTotals(
                new Set<Id>{ purchase.Id }
        );
        Test.stopTest();

        // === Assert ===
        Purchase__c updatedPurchase = [
                SELECT TotalItems__c, GrandTotal__c
                FROM Purchase__c
                WHERE Id = :purchase.Id
        ];

        System.assertEquals(
                0,
                updatedPurchase.TotalItems__c,
                'TotalItems should handle null Amount__c'
        );

        System.assertEquals(
                0,
                updatedPurchase.GrandTotal__c,
                'GrandTotal should handle null UnitCost__c'
        );
    }
}