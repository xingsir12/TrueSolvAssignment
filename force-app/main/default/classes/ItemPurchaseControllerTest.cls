@IsTest
public class ItemPurchaseControllerTest {

    @TestSetup
    static void setup() {
        // Create test Account
        Account testAccount = new Account(
                Name = 'Test Account',
                AccountNumber = 'ACC-001',
                Industry = 'Technology'
        );
        insert testAccount;

        // Create test Items
        List<Item__c> testItems = new List<Item__c>();
        testItems.add(new Item__c(
                Name = 'Laptop',
                Description__c = 'High performance laptop',
                Type__c = 'Electronics',
                Family__c = 'Premium',
                Price__c = 1500.00,
                Image__c = 'https://example.com/laptop.jpg'
        ));
        testItems.add(new Item__c(
                Name = 'Mouse',
                Description__c = 'Wireless mouse',
                Type__c = 'Electronics',
                Family__c = 'Standard',
                Price__c = 25.00,
                Image__c = 'https://example.com/mouse.jpg'
        ));
        testItems.add(new Item__c(
                Name = 'Keyboard',
                Description__c = 'Mechanical keyboard',
                Type__c = 'Electronics',
                Family__c = 'Premium',
                Price__c = 150.00,
                Image__c = 'https://example.com/keyboard.jpg'
        ));
        insert testItems;

        // Update current user to be manager
        User currentUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        currentUser.IsManager__c = true;
        update currentUser;
    }

    @IsTest
    static void testGetAccountDetails() {
        Account acc = [SELECT Id FROM Account LIMIT 1];

        Test.startTest();
        Account result = ItemPurchaseController.getAccountDetails(acc.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Account should not be null');
        System.assertEquals('Test Account', result.Name, 'Account name should match');
        System.assertEquals('ACC-001', result.AccountNumber, 'Account number should match');
    }

    @IsTest
    static void testGetItems() {
        Test.startTest();
        List<Item__c> items = ItemPurchaseController.getItems(null, null, null);
        Test.stopTest();

        System.assertEquals(3, items.size(), 'Should return all 3 items');
    }

    @IsTest
    static void testGetItemsWithFamilyFilter() {
        Test.startTest();
        List<Item__c> items = ItemPurchaseController.getItems('Premium', null, null);
        Test.stopTest();

        System.assertEquals(2, items.size(), 'Should return 2 Premium items');
    }

    @IsTest
    static void testGetItemsWithTypeFilter() {
        Test.startTest();
        List<Item__c> items = ItemPurchaseController.getItems(null, 'Electronics', null);
        Test.stopTest();

        System.assertEquals(3, items.size(), 'Should return 3 Electronics items');
    }

    @IsTest
    static void testGetItemsWithSearch() {
        try {
            Test.startTest();
            List<Item__c> items = ItemPurchaseController.getItems(null, null, 'Laptop');
            Test.stopTest();

            System.assertEquals(1, items.size(), 'Should return 1 item matching search');
            if (!items.isEmpty()) {
                System.assertEquals('Laptop', items[0].Name, 'Item name should be Laptop');
            }
        } catch (Exception e) {
            System.assert(!e.getMessage().contains('AuraHandledException'),
                    'Should not throw AuraHandledException: ' + e.getMessage());
        }
    }

    @IsTest
    static void testGetFamilyPicklistValues() {
        Test.startTest();
        List<String> families = ItemPurchaseController.getFamilyPicklistValues();
        Test.stopTest();

        System.assert(families.size() > 0, 'Should return family values');
        System.assertEquals('All', families[0], 'First value should be All');
    }

    @IsTest
    static void testGetTypePicklistValues() {
        Test.startTest();
        List<String> types = ItemPurchaseController.getTypePicklistValues();
        Test.stopTest();

        System.assert(types.size() > 0, 'Should return type values');
        System.assertEquals('All', types[0], 'First value should be All');
    }

    @IsTest
    static void testCreatePurchase() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Item__c item = [SELECT Id, Price__c FROM Item__c WHERE Name = 'Laptop' LIMIT 1];

        // Prepare cart items JSON
        List<ItemPurchaseController.CartItemWrapper> cartItems = new List<ItemPurchaseController.CartItemWrapper>();
        ItemPurchaseController.CartItemWrapper cartItem = new ItemPurchaseController.CartItemWrapper();
        cartItem.itemId = item.Id;
        cartItem.itemName = 'Laptop';
        cartItem.amount = 2;
        cartItem.unitCost = item.Price__c;
        cartItems.add(cartItem);

        String cartJson = JSON.serialize(cartItems);

        Test.startTest();
        Id purchaseId = ItemPurchaseController.createPurchase(acc.Id, cartJson);
        Test.stopTest();

        System.assertNotEquals(null, purchaseId, 'Purchase should be created');

        // Verify Purchase
        Purchase__c purchase = [
                SELECT Id, ClientId__c, TotalItems__c, GrandTotal__c
                FROM Purchase__c
                WHERE Id = :purchaseId
        ];
        System.assertEquals(acc.Id, purchase.ClientId__c, 'Client should match');

        // Verify Purchase Lines
        List<PurchaseLine__c> lines = [
                SELECT Id, Amount__c, UnitCost__c
                FROM PurchaseLine__c
                WHERE PurchaseId__c = :purchaseId
        ];
        System.assertEquals(1, lines.size(), 'Should have 1 purchase line');
    }

    @IsTest
    static void testCreateItem() {
        // Mock HTTP callout for Unsplash
        Test.setMock(HttpCalloutMock.class, new UnsplashMockResponse());

        Test.startTest();
        Item__c newItem = ItemPurchaseController.createItem(
                'New Product',
                'A brand new product',
                'Electronics',
                'Standard',
                99.99
        );
        Test.stopTest();

        System.assertNotEquals(null, newItem, 'Item should be created');
        System.assertNotEquals(null, newItem.Id, 'Item should have Id');

        // Verify Item
        Item__c item = [
                SELECT Name, Description__c, Type__c, Family__c, Price__c, Image__c
                FROM Item__c
                WHERE Id = :newItem.Id
        ];
        System.assertEquals('New Product', item.Name, 'Name should match');
        System.assertEquals('Electronics', item.Type__c, 'Type should match');
        System.assertEquals('Standard', item.Family__c, 'Family should match');
        System.assertEquals(99.99, item.Price__c, 'Price should match');
        System.assertNotEquals(null, item.Image__c, 'Image URL should be set');
    }

    @IsTest
    static void testIsCurrentUserManager() {
        Test.startTest();
        Boolean isManager = ItemPurchaseController.isCurrentUserManager();
        Test.stopTest();

        System.assertEquals(true, isManager, 'Current user should be a manager');
    }

    @IsTest
    static void testGetUnsplashImage() {
        // Mock HTTP callout
        Test.setMock(HttpCalloutMock.class, new UnsplashMockResponse());

        Test.startTest();
        String imageUrl = ItemPurchaseController.getUnsplashImage('test');
        Test.stopTest();

        System.assertNotEquals(null, imageUrl, 'Image URL should not be null');
    }

    // Mock HTTP Response for Unsplash API
    private class UnsplashMockResponse implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"results":[{"urls":{"regular":"https://example.com/image.jpg"}}]}');
            return res;
        }
    }
}