public with sharing class ItemPurchaseController {

    /**
     * Get Account details by Id
     * @param accountId - Account record Id
     * @return Account record with Name, AccountNumber, Industry
     */
    @AuraEnabled(Cacheable=true)
    public static Account getAccountDetails(Id accountId) {
        try {
            return [
                    SELECT Id, Name, AccountNumber, Industry
                    FROM Account
                    WHERE Id = :accountId
                    LIMIT 1
            ];
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching account details: ' + e.getMessage());
        }
    }

    /**
     * Get all Items with optional filtering
     * @param familyFilter - Filter by Family picklist value
     * @param typeFilter - Filter by Type picklist value
     * @param searchTerm - Search in Name and Description
     * @return List of Items matching criteria
     */
    @AuraEnabled(Cacheable=true)
    public static List<Item__c> getItems(String familyFilter, String typeFilter, String searchTerm) {
        try {
            String query = 'SELECT Id, Name, Description__c, Type__c, Family__c, Image__c, Price__c FROM Item__c WHERE Id != null';

            // Apply Family filter
            if (String.isNotBlank(familyFilter) && familyFilter != 'All') {
                query += ' AND Family__c = :familyFilter';
            }

            // Apply Type filter
            if (String.isNotBlank(typeFilter) && typeFilter != 'All') {
                query += ' AND Type__c = :typeFilter';
            }

            // Apply Search term
            if (String.isNotBlank(searchTerm)) {
                String searchPattern = '%' + searchTerm + '%';
                query += ' AND (Name LIKE :searchPattern OR Description__c LIKE :searchPattern)';
            }

            query += ' ORDER BY Name ASC LIMIT 1000';

            return Database.query(query);
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching items: ' + e.getMessage());
        }
    }

    /**
     * Get picklist values for Family field
     * @return List of Family picklist values
     */
    @AuraEnabled(Cacheable=true)
    public static List<String> getFamilyPicklistValues() {
        List<String> picklistValues = new List<String>{'All'};
        try {
            Schema.DescribeFieldResult fieldResult = Item__c.Family__c.getDescribe();
            List<Schema.PicklistEntry> ple = fieldResult.getPicklistValues();
            for (Schema.PicklistEntry entry : ple) {
                picklistValues.add(entry.getValue());
            }
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching family picklist: ' + e.getMessage());
        }
        return picklistValues;
    }

    /**
     * Get picklist values for Type field
     * @return List of Type picklist values
     */
    @AuraEnabled(Cacheable=true)
    public static List<String> getTypePicklistValues() {
        List<String> picklistValues = new List<String>{'All'};
        try {
            Schema.DescribeFieldResult fieldResult = Item__c.Type__c.getDescribe();
            List<Schema.PicklistEntry> ple = fieldResult.getPicklistValues();
            for (Schema.PicklistEntry entry : ple) {
                picklistValues.add(entry.getValue());
            }
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching type picklist: ' + e.getMessage());
        }
        return picklistValues;
    }

    /**
     * Create Purchase and Purchase Lines
     * @param accountId - Account Id for ClientId__c
     * @param cartItems - JSON string of cart items [{itemId, amount, unitCost}]
     * @return Created Purchase record Id
     */
    @AuraEnabled
    public static Id createPurchase(Id accountId, String cartItems) {
        try {
            // Parse cart items
            List<CartItemWrapper> items = (List<CartItemWrapper>) JSON.deserialize(
                    cartItems,
                    List<CartItemWrapper>.class
            );

            if (items == null || items.isEmpty()) {
                throw new AuraHandledException('Cart is empty');
            }

            // Create Purchase record
            Purchase__c purchase = new Purchase__c(
                    ClientId__c = accountId
            );
            insert purchase;

            // Create Purchase Lines
            List<PurchaseLine__c> purchaseLines = new List<PurchaseLine__c>();
            for (CartItemWrapper item : items) {
                PurchaseLine__c line = new PurchaseLine__c(
                        PurchaseId__c = purchase.Id,
                        ItemId__c = item.itemId,
                        Amount__c = item.amount,
                        UnitCost__c = item.unitCost
                );
                purchaseLines.add(line);
            }

            if (!purchaseLines.isEmpty()) {
                insert purchaseLines;
            }

            return purchase.Id;

        } catch (Exception e) {
            throw new AuraHandledException('Error creating purchase: ' + e.getMessage());
        }
    }

    /**
     * Create new Item with Unsplash image
     * @param itemName - Name of the item
     * @param description - Description
     * @param itemType - Type picklist value
     * @param family - Family picklist value
     * @param price - Price
     * @return Created Item record
     */
    @AuraEnabled
    public static Item__c createItem(String itemName, String description, String itemType, String family, Decimal price) {
        try {
            // Get image URL from Unsplash
            String imageUrl = getUnsplashImage(itemName);

            // Create Item
            Item__c newItem = new Item__c(
                    Name = itemName,
                    Description__c = description,
                    Type__c = itemType,
                    Family__c = family,
                    Price__c = price,
                    Image__c = imageUrl
            );
            insert newItem;

            return newItem;

        } catch (Exception e) {
            throw new AuraHandledException('Error creating item: ' + e.getMessage());
        }
    }

    /**
     * Get image URL from Unsplash API
     * @param searchQuery - Search term for image
     * @return Image URL or default placeholder
     */
    @AuraEnabled
    public static String getUnsplashImage(String searchQuery) {
        try {
            // Unsplash API endpoint
            String endpoint = 'https://api.unsplash.com/search/photos';
            String accessKey = 'm134DaarBYEpYzghDg3Y7mMbSRv0RKQrTgVH8vXaE0g'; // Replace with actual key

            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint + '?query=' + EncodingUtil.urlEncode(searchQuery, 'UTF-8') + '&per_page=1');
            req.setMethod('GET');
            req.setHeader('Authorization', 'Client-ID ' + accessKey);
            req.setTimeout(60000);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> jsonResponse = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                List<Object> results = (List<Object>) jsonResponse.get('results');

                if (results != null && !results.isEmpty()) {
                    Map<String, Object> firstResult = (Map<String, Object>) results[0];
                    Map<String, Object> urls = (Map<String, Object>) firstResult.get('urls');
                    return (String) urls.get('regular');
                }
            }

            // Return placeholder if no image found
            return 'https://via.placeholder.com/400x300?text=' + EncodingUtil.urlEncode(searchQuery, 'UTF-8');

        } catch (Exception e) {
            // Return placeholder on error
            return 'https://via.placeholder.com/400x300?text=No+Image';
        }
    }

    /**
     * Check if current user is a manager
     * @return Boolean indicating if user has IsManager__c = true
     */
    @AuraEnabled(Cacheable=true)
    public static Boolean isCurrentUserManager() {
        try {
            User currentUser = [
                    SELECT Id, IsManager__c
                    FROM User
                    WHERE Id = :UserInfo.getUserId()
                    LIMIT 1
            ];
            return currentUser.IsManager__c;
        } catch (Exception e) {
            return false;
        }
    }

    /**
     * Wrapper class for cart items
     */
    public class CartItemWrapper {
        @AuraEnabled public Id itemId { get; set; }
        @AuraEnabled public String itemName { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
        @AuraEnabled public Decimal unitCost { get; set; }
    }
}