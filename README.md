# Item Purchase Tool - Salesforce Assignment

## Overview
Lightning Web Component application for item purchasing with shopping cart functionality.

## Features
- Browse and filter items by Family and Type
- Search items by name and description
- Shopping cart management
- Automatic purchase total calculations
- Manager-only item creation with Unsplash API integration

## Installation
1. Clone repository
2. Deploy: `sf project deploy start -d force-app/main/default`
3. Add component to Account Record Page via Lightning App Builder
4. Create test data (Items)

## Test Coverage
>75% Apex code coverage

## Components
- Custom Objects: Item__c, Purchase__c, PurchaseLine__c
- Apex Classes: ItemPurchaseController, PurchaseTriggerHandler
- LWC: itemPurchaseTool
- Triggers: PurchaseTrigger

## Author
Danil Chigrin