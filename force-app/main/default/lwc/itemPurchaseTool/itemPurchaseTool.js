import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import getAccountDetails from '@salesforce/apex/ItemPurchaseController.getAccountDetails';
import getItems from '@salesforce/apex/ItemPurchaseController.getItems';
import getFamilyPicklistValues from '@salesforce/apex/ItemPurchaseController.getFamilyPicklistValues';
import getTypePicklistValues from '@salesforce/apex/ItemPurchaseController.getTypePicklistValues';
import createPurchase from '@salesforce/apex/ItemPurchaseController.createPurchase';
import createItem from '@salesforce/apex/ItemPurchaseController.createItem';
import isCurrentUserManager from '@salesforce/apex/ItemPurchaseController.isCurrentUserManager';

export default class ItemPurchaseTool extends NavigationMixin(LightningElement) {
    @api recordId; // Account Id from page context

    // Reactive properties
    @track account;
    @track accountName = '';
    @track accountNumber = '';
    @track accountIndustry = '';

    @track items = [];
    @track selectedFamily = 'All';
    @track selectedType = 'All';
    @track searchTerm = '';
    @track familyOptions = [];
    @track typeOptions = [];

    @track cart = [];
    @track showCart = false;

    @track showItemDetails = false;
    @track selectedItem = null;
    @track showCreateItem = false;

    @track newItemName = '';
    @track newItemDescription = '';
    @track newItemType = '';
    @track newItemFamily = '';
    @track newItemPrice = 0;

    @track isManager = false;

    searchTimeout;

    // Computed properties
    get itemsCount() {
        return this.items ? this.items.length : 0;
    }

    get hasItems() {
        return this.items && this.items.length > 0;
    }

    get cartItemsCount() {
        return this.cart.length;
    }

    get hasCartItems() {
        return this.cart.length > 0;
    }

    get cartTotal() {
        return this.cart.reduce((total, item) => total + item.subtotal, 0);
    }

    get familyOptionsWithoutAll() {
        return this.familyOptions.filter(opt => opt.value !== 'All');
    }

    get typeOptionsWithoutAll() {
        return this.typeOptions.filter(opt => opt.value !== 'All');
    }

    // Lifecycle hooks
    connectedCallback() {
        this.loadAccountDetails();
        this.loadPicklistValues();
        this.loadItems();
        this.checkUserPermissions();
    }

    // Load Account details
    loadAccountDetails() {
        if (this.recordId) {
            getAccountDetails({ accountId: this.recordId })
                .then(result => {
                    if (result) {
                        this.account = result;
                        this.accountName = result.Name || '';
                        this.accountNumber = result.AccountNumber || 'N/A';
                        this.accountIndustry = result.Industry || 'N/A';
                    }
                })
                .catch(error => {
                    this.showToast('Error', 'Error loading account details: ' + this.getErrorMessage(error), 'error');
                });
        }
    }

    // Load picklist values
    loadPicklistValues() {
        // Load Family values
        getFamilyPicklistValues()
            .then(result => {
                if (result) {
                    this.familyOptions = result.map(value => ({
                        label: value,
                        value: value
                    }));
                }
            })
            .catch(error => {
                this.showToast('Error', 'Error loading family values: ' + this.getErrorMessage(error), 'error');
            });

        // Load Type values
        getTypePicklistValues()
            .then(result => {
                if (result) {
                    this.typeOptions = result.map(value => ({
                        label: value,
                        value: value
                    }));
                }
            })
            .catch(error => {
                this.showToast('Error', 'Error loading type values: ' + this.getErrorMessage(error), 'error');
            });
    }

    // Load items with filters
    loadItems() {
        const family = this.selectedFamily === 'All' ? null : this.selectedFamily;
        const type = this.selectedType === 'All' ? null : this.selectedType;
        const search = this.searchTerm || null;

        getItems({ familyFilter: family, typeFilter: type, searchTerm: search })
            .then(result => {
                this.items = result || [];
            })
            .catch(error => {
                this.showToast('Error', 'Error loading items: ' + this.getErrorMessage(error), 'error');
            });
    }

    // Check user permissions
    checkUserPermissions() {
        isCurrentUserManager()
            .then(result => {
                this.isManager = result === true;
            })
            .catch(error => {
                console.error('Error checking user permissions:', error);
                this.isManager = false;
            });
    }

    // Filter handlers
    handleFamilyChange(event) {
        this.selectedFamily = event.detail.value;
        this.loadItems();
    }

    handleTypeChange(event) {
        this.selectedType = event.detail.value;
        this.loadItems();
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value;
        // Debounce search
        clearTimeout(this.searchTimeout);
        this.searchTimeout = setTimeout(() => {
            this.loadItems();
        }, 500);
    }

    // Item details modal
    openItemDetails(event) {
        const itemId = event.target.dataset.id;
        this.selectedItem = this.items.find(item => item.Id === itemId);
        this.showItemDetails = true;
    }

    closeItemDetails() {
        this.showItemDetails = false;
        this.selectedItem = null;
    }

    // Cart operations
    addToCart(event) {
        const itemId = event.target.dataset.id;
        const item = this.items.find(i => i.Id === itemId);

        if (item) {
            // Check if item already in cart
            const existingItem = this.cart.find(c => c.itemId === itemId);

            if (existingItem) {
                // Increment amount
                existingItem.amount += 1;
                existingItem.subtotal = existingItem.amount * existingItem.unitCost;
            } else {
                // Add new item to cart
                this.cart.push({
                    itemId: item.Id,
                    itemName: item.Name,
                    unitCost: item.Price__c,
                    amount: 1,
                    subtotal: item.Price__c
                });
            }

            // Force reactivity
            this.cart = [...this.cart];

            this.showToast('Success', item.Name + ' added to cart', 'success');
        }
    }

    updateCartAmount(event) {
        const itemId = event.target.dataset.id;
        const newAmount = parseInt(event.target.value, 10);

        const cartItem = this.cart.find(c => c.itemId === itemId);
        if (cartItem && newAmount > 0) {
            cartItem.amount = newAmount;
            cartItem.subtotal = cartItem.amount * cartItem.unitCost;
            this.cart = [...this.cart];
        } else if (cartItem && newAmount <= 0) {
            // Remove if amount is 0 or negative
            this.cart = this.cart.filter(c => c.itemId !== itemId);
        }
    }

    removeFromCart(event) {
        const itemId = event.target.dataset.id;
        this.cart = this.cart.filter(c => c.itemId !== itemId);
        this.showToast('Success', 'Item removed from cart', 'success');
    }

    openCart() {
        this.showCart = true;
    }

    closeCart() {
        this.showCart = false;
    }

    // Checkout
    checkout() {
        if (!this.recordId) {
            this.showToast('Error', 'Account ID is missing', 'error');
            return;
        }

        if (this.cart.length === 0) {
            this.showToast('Warning', 'Cart is empty', 'warning');
            return;
        }

        // Format cart data for Apex (only send required fields)
        const cartForApex = this.cart.map(item => ({
            itemId: item.itemId,
            amount: item.amount,
            unitCost: item.unitCost
        }));

        const cartJson = JSON.stringify(cartForApex);

        createPurchase({ accountId: this.recordId, cartItems: cartJson })
            .then(purchaseId => {
                this.showToast('Success', 'Purchase created successfully!', 'success');

                // Clear cart
                this.cart = [];
                this.showCart = false;

                // Navigate to Purchase record
                this[NavigationMixin.Navigate]({
                    type: 'standard__recordPage',
                    attributes: {
                        recordId: purchaseId,
                        objectApiName: 'Purchase__c',
                        actionName: 'view'
                    }
                });
            })
            .catch(error => {
                this.showToast('Error', 'Error creating purchase: ' + this.getErrorMessage(error), 'error');
            });
    }

    // Create Item modal
    openCreateItemModal() {
        this.showCreateItem = true;
        this.resetNewItemForm();
    }

    closeCreateItemModal() {
        this.showCreateItem = false;
        this.resetNewItemForm();
    }

    resetNewItemForm() {
        this.newItemName = '';
        this.newItemDescription = '';
        this.newItemType = '';
        this.newItemFamily = '';
        this.newItemPrice = 0;
    }

    handleNewItemName(event) {
        this.newItemName = event.target.value;
    }

    handleNewItemDescription(event) {
        this.newItemDescription = event.target.value;
    }

    handleNewItemType(event) {
        this.newItemType = event.detail.value;
    }

    handleNewItemFamily(event) {
        this.newItemFamily = event.detail.value;
    }

    handleNewItemPrice(event) {
        this.newItemPrice = parseFloat(event.target.value) || 0;
    }

    handleCreateItem() {
        // Validation
        if (!this.newItemName || !this.newItemType || !this.newItemFamily || !this.newItemPrice) {
            this.showToast('Error', 'Please fill in all required fields', 'error');
            return;
        }

        createItem({
            itemName: this.newItemName,
            description: this.newItemDescription,
            itemType: this.newItemType,
            family: this.newItemFamily,
            price: this.newItemPrice
        })
            .then(result => {
                this.showToast('Success', 'Item created successfully!', 'success');
                this.closeCreateItemModal();
                this.loadItems(); // Refresh items list
            })
            .catch(error => {
                this.showToast('Error', 'Error creating item: ' + this.getErrorMessage(error), 'error');
            });
    }

    // Utility: Get error message
    getErrorMessage(error) {
        if (error.body && error.body.message) {
            return error.body.message;
        } else if (error.message) {
            return error.message;
        }
        return 'Unknown error';
    }

    // Utility: Show toast
    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }
}