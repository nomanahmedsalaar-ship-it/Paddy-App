import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:paddy_app/data/local_database.dart';
import 'package:paddy_app/data/purchase_record.dart';
import 'package:paddy_app/data/purchase_repository.dart';
import 'package:paddy_app/data/party_repository.dart';
import 'package:paddy_app/data/sale_repository.dart';
import 'package:paddy_app/data/payment_repository.dart';
import 'package:paddy_app/data/sale_record.dart';
import 'package:paddy_app/data/stock_summary.dart';
import 'package:paddy_app/data/stock_movement_repository.dart';
import 'package:paddy_app/data/farmer_repository.dart';
import 'package:paddy_app/main.dart';
import 'package:paddy_app/sale_pages.dart';

late Directory testDirectory;
late PurchaseRepository repository;
late PartyRepository partyRepository;
late SaleRepository saleRepository;
late PaymentRepository paymentRepository;
late StockMovementRepository stockMovementRepository;

void main() {
  setUpAll(sqfliteFfiInit);

  setUp(() async {
    testDirectory = await Directory.systemTemp.createTemp('paddy_app_test_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${testDirectory.path}/paddy_test.db',
    );
    repository = PurchaseRepository(database);
    partyRepository = PartyRepository(database);
    saleRepository = SaleRepository(database);
    paymentRepository = PaymentRepository(database);
    stockMovementRepository = StockMovementRepository(database);
  });

  tearDown(() async {
    await repository.close();
    await testDirectory.delete(recursive: true);
  });

  test('calculates purchase total using integer paisa', () {
    expect(calculatePurchaseTotalPaisa('10', '2500'), 2500000);
    expect(calculatePurchaseTotalPaisa('1.125', '2500.50'), 281306);
    expect(calculatePurchaseTotalPaisa('0', '10'), isNull);
    expect(calculatePurchaseTotalPaisa('1.0001', '10'), isNull);
    expect(formatPaisa(2500000), '25,000.00');
  });

  test('saved purchases remain available from the local database', () async {
    await repository.savePurchase(
      supplier: 'Ali',
      variety: 'IRRI-6',
      quantity: '10',
      unit: 'Maund',
      rate: '2500',
    );

    await repository.close();
    repository = PurchaseRepository(
      LocalDatabase(
        factory: databaseFactoryFfi,
        databasePath: '${testDirectory.path}/paddy_test.db',
      ),
    );
    final records = await repository.listPurchases();
    expect(records, hasLength(1));
    expect(records.single.supplier, 'Ali');
    expect(records.single.variety, 'IRRI-6');
    expect(records.single.totalPaisa, 2500000);
  });

  testWidgets('purchase register corrects total and shows immutable history',
      (tester) async {
    await repository.savePurchase(
      supplier: 'Ali Supplier',
      variety: 'IRRI-6',
      quantity: '10',
      unit: 'Maund',
      rate: '2500',
    );
    await tester.pumpWidget(MaterialApp(
      home: PurchaseRegisterPage(repository: repository),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Correct purchase amount'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Correct total (PKR)'),
      '24000',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Correction reason (required)'),
      'Supplier invoice checked',
    );
    await tester.tap(find.text('Save correction'));
    await tester.pumpAndSettle();

    expect(find.text('PKR 24,000.00'), findsOneWidget);
    expect(find.text('1 amount, 0 quantity correction(s)'), findsOneWidget);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Amount correction history'));
    await tester.pumpAndSettle();
    expect(find.text('Kharid correction history'), findsOneWidget);
    expect(find.textContaining('Supplier invoice checked'), findsOneWidget);
    expect(find.textContaining('PKR 25,000.00 → PKR 24,000.00'), findsOneWidget);
  });

  testWidgets('shows trader and farmer workspaces', (tester) async {
    await tester.pumpWidget(PaddyApp(purchaseRepository: repository, partyRepository: partyRepository));
    expect(find.text('Tijarat / Trader'), findsOneWidget);
    expect(find.text('Zaraat / Farmer'), findsOneWidget);
  });

  testWidgets('opens purchase entry from trader workspace', (tester) async {
    await tester.pumpWidget(PaddyApp(purchaseRepository: repository));
    await tester.tap(find.text('Tijarat / Trader'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nayi kharid'));
    await tester.pumpAndSettle();
    expect(find.text('Nayi paddy kharid'), findsOneWidget);
    expect(find.text('Supplier / Bechnay walay ka naam'), findsOneWidget);
  });

  testWidgets('confirms and saves a purchase to the register', (tester) async {
    await tester.pumpWidget(PaddyApp(purchaseRepository: repository));
    await tester.tap(find.text('Tijarat / Trader'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nayi kharid'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Ali');
    await tester.enterText(find.byType(TextFormField).at(1), 'IRRI-6');
    await tester.enterText(find.byKey(const ValueKey('quantity')), '10');
    await tester.enterText(find.byKey(const ValueKey('rate')), '2500');
    await tester.pump();

    expect(find.text('PKR 25,000.00'), findsOneWidget);
    final confirmButton = find.text('Tafseel check aur tasdeeq karein');
    await tester.scrollUntilVisible(
      confirmButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    expect(find.text('Kharid ki tasdeeq'), findsOneWidget);
    expect(find.textContaining('Kul raqam: PKR 25,000.00'), findsOneWidget);
    await tester.tap(find.text('Haan, tasdeeq'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(await repository.listPurchases(), hasLength(1));

    expect(find.text('Trader — Digital Munshi'), findsOneWidget);
    await tester.tap(find.text('Kharid register'));
    // The save confirmation SnackBar may still be animating; the register
    // itself is asynchronous, so wait for its FutureBuilder without settling
    // every route/scaffold animation.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Ali'), findsOneWidget);
    expect(find.textContaining('IRRI-6'), findsOneWidget);
    expect(find.text('PKR 25,000.00'), findsOneWidget);
  });

  testWidgets('does not confirm a purchase with missing supplier',
      (tester) async {
    await tester.pumpWidget(PaddyApp(purchaseRepository: repository));
    await tester.tap(find.text('Tijarat / Trader'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nayi kharid'));
    await tester.pumpAndSettle();

    final confirmButton = find.text('Tafseel check aur tasdeeq karein');
    await tester.scrollUntilVisible(
      confirmButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    expect(find.text('Kharid ki tasdeeq'), findsNothing);
    expect(find.text('Yeh maloomat zaroori hai'), findsNWidgets(2));
  });

  test('party khata stores entries and calculates the running balance', () async {
    final partyId = await partyRepository.addParty(
      name: 'Ahmed Traders',
      phone: '03001234567',
      category: 'Customer',
    );
    await partyRepository.addLedgerEntry(
      partyId: partyId,
      description: 'Udhar diya',
      amount: '1200.50',
      partyOwesUs: true,
    );
    await partyRepository.addLedgerEntry(
      partyId: partyId,
      description: 'Payment mili',
      amount: '200.25',
      partyOwesUs: false,
    );

    final parties = await partyRepository.listParties();
    final entries = await partyRepository.listEntries(partyId);
    expect(parties, hasLength(1));
    expect(parties.single.name, 'Ahmed Traders');
    expect(entries, hasLength(2));
    expect(await partyRepository.getBalancePaisa(partyId), 100025);
  });

  test('sale saves atomically and adds customer receivable to Khata', () async {
    final customerId = await partyRepository.addParty(
      name: 'Buyer Traders',
      category: 'Customer',
    );
    final saleId = await saleRepository.saveSale(
      partyId: customerId,
      buyer: 'Buyer Traders',
      variety: 'IRRI-6',
      quantity: '10',
      unit: 'Maund',
      rate: '2500.50',
    );

    final sales = await saleRepository.listSales();
    final entries = await partyRepository.listEntries(customerId);
    expect(saleId, greaterThan(0));
    expect(sales, hasLength(1));
    expect(sales.single.totalPaisa, 2500500);
    expect(entries, hasLength(1));
    expect(entries.single.balanceDeltaPaisa, 2500500);
    expect(await partyRepository.getBalancePaisa(customerId), 2500500);
  });

  test('sale rejects supplier and leaves both sale and ledger unchanged', () async {
    final supplierId = await partyRepository.addParty(
      name: 'Supplier Only',
      category: 'Supplier',
    );

    await expectLater(
      saleRepository.saveSale(
        partyId: supplierId,
        buyer: 'Supplier Only',
        variety: 'IRRI-6',
        quantity: '2',
        unit: 'Maund',
        rate: '3000',
      ),
      throwsArgumentError,
    );
    expect(await saleRepository.listSales(), isEmpty);
    expect(await partyRepository.listEntries(supplierId), isEmpty);
    expect(await partyRepository.getBalancePaisa(supplierId), 0);
  });

  test('stock summary subtracts sales from purchases without mixing units', () {
    final summary = StockSummaryLine.calculate(
      purchases: [
        PurchaseRecord(
          supplier: 'Supplier',
          variety: 'IRRI-6',
          quantity: '10',
          unit: 'Maund',
          rate: '2500',
          totalPaisa: 2500000,
          createdAt: '2026-12-26T00:00:00Z',
        ),
        PurchaseRecord(
          supplier: 'Supplier',
          variety: 'IRRI-6',
          quantity: '500',
          unit: 'Kg',
          rate: '100',
          totalPaisa: 5000000,
          createdAt: '2026-12-26T00:00:00Z',
        ),
      ],
      sales: [
        SaleRecord(
          buyer: 'Buyer',
          partyId: 1,
          variety: 'IRRI-6',
          quantity: '2.5',
          unit: 'Maund',
          rate: '3000',
          totalPaisa: 750000,
          createdAt: '2026-12-26T00:00:00Z',
        ),
      ],
    );

    expect(summary, hasLength(2));
    final maund = summary.singleWhere((line) => line.unit == 'Maund');
    final kg = summary.singleWhere((line) => line.unit == 'Kg');
    expect(maund.availableMilli, 7500);
    expect(kg.availableMilli, 500000);
  });

  test('stock summary uses corrected purchase and sale quantities', () async {
    final purchaseId = await repository.savePurchase(
      supplier: 'Stock supplier',
      variety: 'IRRI-6',
      quantity: '10',
      unit: 'Maund',
      rate: '2500',
    );
    await repository.correctQuantity(
      purchaseId: purchaseId,
      correctedQuantity: '8.5',
      reason: 'Verified purchase weighment',
    );
    final customerId = await partyRepository.addParty(
      name: 'Stock customer',
      category: 'Customer',
    );
    final saleId = await saleRepository.saveSale(
      partyId: customerId,
      buyer: 'Stock customer',
      variety: 'IRRI-6',
      quantity: '3',
      unit: 'Maund',
      rate: '3000',
    );
    await saleRepository.correctQuantity(
      saleId: saleId,
      correctedQuantity: '2.5',
      reason: 'Verified dispatch weighment',
    );

    final summary = StockSummaryLine.calculate(
      purchases: await repository.listPurchases(),
      sales: await saleRepository.listSales(),
    );
    expect(summary.single.purchasedMilli, 8500);
    expect(summary.single.soldMilli, 2500);
    expect(summary.single.availableMilli, 6000);
    expect(await partyRepository.getBalancePaisa(customerId), 750000);
  });

  testWidgets('sale register corrects quantity and shows quantity history',
      (tester) async {
    final customerId = await partyRepository.addParty(
      name: 'Sale UI Customer',
      category: 'Customer',
    );
    await saleRepository.saveSale(
      partyId: customerId,
      buyer: 'Sale UI Customer',
      variety: 'IRRI-6',
      quantity: '4',
      unit: 'Maund',
      rate: '2500',
    );
    await tester.pumpWidget(MaterialApp(
      home: SaleRegisterPage(repository: saleRepository),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Correct quantity'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Correct quantity (Maund)'),
      '3.5',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Correction reason (required)'),
      'Dispatch weight checked',
    );
    await tester.tap(find.text('Save correction'));
    await tester.pumpAndSettle();

    expect(find.textContaining('3.500 Maund'), findsOneWidget);
    expect(find.text('PKR 8,750.00'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quantity correction history'));
    await tester.pumpAndSettle();
    expect(find.text('Sale quantity history'), findsOneWidget);
    expect(find.textContaining('Dispatch weight checked'), findsOneWidget);
    expect(await partyRepository.getBalancePaisa(customerId), 875000);
  });

  testWidgets('purchase register corrects quantity and records its history',
      (tester) async {
    await repository.savePurchase(
      supplier: 'Quantity Supplier',
      variety: 'IRRI-6',
      quantity: '10',
      unit: 'Maund',
      rate: '2500',
    );
    await tester.pumpWidget(MaterialApp(
      home: PurchaseRegisterPage(repository: repository),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Correct quantity'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Correct quantity (Maund)'),
      '8.5',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Correction reason (required)'),
      'Weighbridge verified',
    );
    await tester.tap(find.text('Save correction'));
    await tester.pumpAndSettle();

    expect(find.textContaining('8.500 Maund'), findsOneWidget);
    expect(find.text('1 amount, 1 quantity correction(s)'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quantity correction history'));
    await tester.pumpAndSettle();
    expect(find.text('Kharid quantity history'), findsOneWidget);
    expect(find.textContaining('Weighbridge verified'), findsOneWidget);
  });

  test('opening stock and adjustments are persisted and affect balance', () async {
    await stockMovementRepository.addMovement(
      variety: 'IRRI-6',
      unit: 'Maund',
      movementType: 'Opening',
      quantity: '20',
      reason: 'Purana godown stock',
    );
    await stockMovementRepository.addMovement(
      variety: 'IRRI-6',
      unit: 'Maund',
      movementType: 'Increase',
      quantity: '2.5',
      reason: 'Stock count correction',
    );
    await stockMovementRepository.addMovement(
      variety: 'IRRI-6',
      unit: 'Maund',
      movementType: 'Decrease',
      quantity: '1',
      reason: 'Damage / shortage',
    );

    final movements = await stockMovementRepository.listMovements();
    expect(movements, hasLength(3));
    expect(movements.first.reason, 'Damage / shortage');
    final summary = StockSummaryLine.calculate(
      purchases: [],
      sales: [],
      movements: movements,
    );
    expect(summary.single.openingMilli, 20000);
    expect(summary.single.adjustmentMilli, 1500);
    expect(summary.single.availableMilli, 21500);
    expect(formatStockQuantity(-500), '-0.5');
  });

  test('customer receipt reduces receivable balance atomically', () async {
    final customerId = await partyRepository.addParty(
      name: 'Customer Account',
      category: 'Customer',
    );
    await saleRepository.saveSale(
      partyId: customerId,
      buyer: 'Customer Account',
      variety: 'IRRI-6',
      quantity: '4',
      unit: 'Maund',
      rate: '2500',
    );

    final paymentId = await paymentRepository.savePayment(
      partyId: customerId,
      partyName: 'Customer Account',
      direction: 'Received',
      amount: '2500.75',
      description: 'Cash receipt',
    );

    expect(paymentId, greaterThan(0));
    expect((await paymentRepository.listPayments()), hasLength(1));
    expect(await partyRepository.getBalancePaisa(customerId), 749925);
    final entries = await partyRepository.listEntries(customerId);
    expect(entries, hasLength(2));
    expect(entries.first.balanceDeltaPaisa, -250075);
  });

  test('supplier payment reduces payable and wrong direction is rejected', () async {
    final supplierId = await partyRepository.addParty(
      name: 'Supplier Account',
      category: 'Supplier',
    );
    await partyRepository.addLedgerEntry(
      partyId: supplierId,
      description: 'Purchase payable',
      amount: '5000',
      partyOwesUs: false,
    );
    await paymentRepository.savePayment(
      partyId: supplierId,
      partyName: 'Supplier Account',
      direction: 'Paid',
      amount: '1500',
      description: 'Bank transfer',
    );
    expect(await partyRepository.getBalancePaisa(supplierId), -350000);

    await expectLater(
      paymentRepository.savePayment(
        partyId: supplierId,
        partyName: 'Supplier Account',
        direction: 'Received',
        amount: '100',
        description: 'Invalid direction',
      ),
      throwsArgumentError,
    );
    expect(await paymentRepository.listPayments(), hasLength(1));
    expect(await partyRepository.getBalancePaisa(supplierId), -350000);
  });

  testWidgets('trader can open the party register and add a party', (tester) async {
    await tester.pumpWidget(PaddyApp(
      purchaseRepository: repository,
      partyRepository: partyRepository,
    ));
    await tester.tap(find.text('Tijarat / Trader'));
    await tester.pumpAndSettle();
    final khataButton = find.text('Khata');
    await tester.scrollUntilVisible(
      khataButton,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(khataButton);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Party register / Khata'), findsOneWidget);

    await tester.tap(find.text('Naya party'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(TextFormField).at(0), 'Hassan Rice');
    await tester.tap(find.text('Party save karein'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Hassan Rice'), findsOneWidget);
  });
  test('farmer profile, fields and crop seasons persist locally', () async {
    final farmerRepository = FarmerRepository(partyRepository.database);
    await farmerRepository.saveProfile(
      name: 'Abdul Rahman',
      phone: '03001234567',
      village: 'Daur',
    );
    final originalCreatedAt = (await farmerRepository.getProfile())!.createdAt;
    await farmerRepository.saveProfile(
      name: 'Abdul Rahman Updated',
      phone: '03001234567',
      village: 'Daur',
    );
    expect((await farmerRepository.getProfile())!.createdAt, originalCreatedAt);
    final fieldId = await farmerRepository.addField(
      name: 'Khet Number 1',
      area: '12.500',
      areaUnit: 'Acre',
      landStatus: 'Owned',
      location: 'Gaon ke paas',
    );
    await farmerRepository.addSeason(
      fieldId: fieldId,
      crop: 'Chawal',
      variety: 'IRRI-6',
      season: 'Kharif 2027',
      sowingDate: '2027-06-15',
    );

    final profile = await farmerRepository.getProfile();
    final fields = await farmerRepository.listFields();
    final seasons = await farmerRepository.listSeasons();
    expect(profile?.name, 'Abdul Rahman Updated');
    expect(profile?.village, 'Daur');
    expect(fields, hasLength(1));
    expect(fields.single.areaMilli, 12500);
    expect(fields.single.areaUnit, 'Acre');
    expect(seasons, hasLength(1));
    expect(seasons.single.fieldId, fieldId);
    expect(seasons.single.crop, 'Chawal');
    expect(seasons.single.variety, 'IRRI-6');

    await expectLater(
      farmerRepository.addField(
        name: 'Invalid field',
        area: '12.1234',
        areaUnit: 'Acre',
        landStatus: 'Owned',
      ),
      throwsArgumentError,
    );
    await expectLater(
      farmerRepository.addSeason(
        fieldId: fieldId,
        crop: 'Chawal',
        season: 'Kharif 2027',
        sowingDate: '2027-02-30',
      ),
      throwsArgumentError,
    );
  });


  test('farm activities are linked to a crop season and sum exact expenses', () async {
    final farmerRepository = FarmerRepository(partyRepository.database);
    await farmerRepository.saveProfile(name: 'Farmer Test');
    final fieldId = await farmerRepository.addField(
      name: 'Field A',
      area: '4.5',
      areaUnit: 'Acre',
      landStatus: 'Owned',
    );
    final seasonId = await farmerRepository.addSeason(
      fieldId: fieldId,
      crop: 'Chawal',
      season: 'Kharif 2027',
    );

    final irrigationId = await farmerRepository.addActivity(
      seasonId: seasonId,
      activityType: 'Irrigation',
      description: 'Tube-well diesel and operator',
      amount: '1200.50',
      quantity: '3',
      unit: 'Hour',
      occurredOn: '2027-07-01',
    );
    await farmerRepository.addActivity(
      seasonId: seasonId,
      activityType: 'Seed',
      description: 'Seed treatment',
      amount: '300.25',
      occurredOn: '2027-06-20',
    );

    final activities = await farmerRepository.listActivities(seasonId);
    expect(irrigationId, greaterThan(0));
    expect(activities, hasLength(2));
    expect(activities.first.activityType, 'Irrigation');
    expect(activities.first.quantityMilli, 3000);
    expect(await farmerRepository.getSeasonExpensePaisa(seasonId), 150075);

    await expectLater(
      farmerRepository.addActivity(
        seasonId: seasonId,
        activityType: 'Irrigation',
        description: 'Invalid amount precision',
        amount: '12.345',
      ),
      throwsArgumentError,
    );
    expect(await farmerRepository.listActivities(seasonId), hasLength(2));
  });

  test('harvest and farm income persist and calculate season net result exactly', () async {
    final farmerRepository = FarmerRepository(partyRepository.database);
    await farmerRepository.saveProfile(name: 'Harvest Test');
    final fieldId = await farmerRepository.addField(
      name: 'Harvest Field',
      area: '5',
      areaUnit: 'Acre',
      landStatus: 'Owned',
    );
    final seasonId = await farmerRepository.addSeason(
      fieldId: fieldId,
      crop: 'Chawal',
      season: 'Kharif 2027',
    );
    final harvestId = await farmerRepository.addHarvest(
      seasonId: seasonId,
      quantity: '125.750',
      unit: 'Maund',
      quality: 'A grade',
      notes: 'Moisture checked',
      harvestedOn: '2027-11-20',
    );
    await farmerRepository.addActivity(
      seasonId: seasonId,
      activityType: 'Labour',
      description: 'Cutting labour',
      amount: '1500.25',
      occurredOn: '2027-11-19',
    );
    await farmerRepository.addFarmIncome(
      seasonId: seasonId,
      harvestId: harvestId,
      buyer: 'Local mill',
      description: 'First lot sale',
      amount: '125000.75',
      quantity: '50',
      unit: 'Maund',
      saleOn: '2027-11-22',
    );
    await farmerRepository.addHarvest(
      seasonId: seasonId,
      quantity: '500',
      unit: 'Kg',
      harvestedOn: '2027-11-21',
    );
    final harvests = await farmerRepository.listHarvests(seasonId);
    final income = await farmerRepository.listFarmIncome(seasonId);
    final summary = await farmerRepository.getSeasonFinancialSummary(seasonId);
    final yieldSummary = await farmerRepository.getSeasonYieldSummary(seasonId);

    expect(yieldSummary.areaMilli, 5000);
    expect(yieldSummary.areaUnit, 'Acre');
    expect(yieldSummary.lines, hasLength(2));
    final maundYield = yieldSummary.lines.singleWhere((line) => line.unit == 'Maund');
    final kgYield = yieldSummary.lines.singleWhere((line) => line.unit == 'Kg');
    expect(maundYield.totalQuantityMilli, 125750);
    expect(maundYield.yieldPerAreaMilli, 25150);
    expect(kgYield.totalQuantityMilli, 500000);
    expect(kgYield.yieldPerAreaMilli, 100000);

    expect(harvests, hasLength(2));
    final maundHarvest = harvests.singleWhere((record) => record.unit == 'Maund');
    expect(maundHarvest.quantityMilli, 125750);
    expect(maundHarvest.quality, 'A grade');
    expect(income, hasLength(1));
    expect(income.single.harvestId, harvestId);
    expect(income.single.quantityMilli, 50000);
    expect(summary.expensePaisa, 150025);
    expect(summary.incomePaisa, 12500075);
    expect(summary.netPaisa, 12350050);
    expect(summary.areaUnit, 'Acre');
    expect(summary.incomePerAreaPaisa, 2500015);
    expect(summary.expensePerAreaPaisa, 30005);
    expect(summary.netPerAreaPaisa, 2470010);

    await expectLater(
      farmerRepository.addHarvest(
        seasonId: seasonId,
        quantity: '0',
        unit: 'Maund',
      ),
      throwsArgumentError,
    );
    final otherFieldId = await farmerRepository.addField(
      name: 'Other field',
      area: '2',
      areaUnit: 'Acre',
      landStatus: 'Owned',
    );
    final otherSeasonId = await farmerRepository.addSeason(
      fieldId: otherFieldId,
      crop: 'Chawal',
      season: 'Kharif 2027',
    );
    await expectLater(
      farmerRepository.addFarmIncome(
        seasonId: otherSeasonId,
        harvestId: harvestId,
        description: 'Wrong season link',
        amount: '100',
      ),
      throwsArgumentError,
    );
    expect(await farmerRepository.listFarmIncome(otherSeasonId), isEmpty);
  });

  test('per-area yield rounds to three decimals instead of truncating', () async {
    final farmerRepository = FarmerRepository(partyRepository.database);
    await farmerRepository.saveProfile(name: 'Yield Rounding Test');
    final fieldId = await farmerRepository.addField(
      name: 'Three Acre Field',
      area: '3',
      areaUnit: 'Acre',
      landStatus: 'Owned',
    );
    final seasonId = await farmerRepository.addSeason(
      fieldId: fieldId,
      crop: 'Chawal',
      season: 'Kharif 2027',
    );
    await farmerRepository.addHarvest(
      seasonId: seasonId,
      quantity: '2',
      unit: 'Maund',
    );

    final summary = await farmerRepository.getSeasonYieldSummary(seasonId);
    expect(summary.lines.single.yieldPerAreaMilli, 667);
  });

  test('yield per hectare uses the field area unit accurately', () async {
    final farmerRepository = FarmerRepository(partyRepository.database);
    await farmerRepository.saveProfile(name: 'Hectare Test');
    final fieldId = await farmerRepository.addField(
      name: 'Hectare Field',
      area: '2.5',
      areaUnit: 'Hectare',
      landStatus: 'Owned',
    );
    final seasonId = await farmerRepository.addSeason(
      fieldId: fieldId,
      crop: 'Chawal',
      season: 'Kharif 2027',
    );
    await farmerRepository.addHarvest(
      seasonId: seasonId,
      quantity: '25.5',
      unit: 'Maund',
    );

    final summary = await farmerRepository.getSeasonYieldSummary(seasonId);
    expect(summary.areaUnit, 'Hectare');
    expect(summary.areaMilli, 2500);
    expect(summary.lines.single.unit, 'Maund');
    expect(summary.lines.single.yieldPerAreaMilli, 10200);
  });

  testWidgets('farmer workspace opens its real local register', (tester) async {
    final farmerRepository = FarmerRepository(partyRepository.database);
    await tester.pumpWidget(PaddyApp(
      purchaseRepository: repository,
      partyRepository: partyRepository,
      farmerRepository: farmerRepository,
    ));
    await tester.tap(find.text('Zaraat / Farmer'));
    await tester.pumpAndSettle();
    expect(find.text('Farmer profile abhi nahi bana'), findsOneWidget);
    expect(find.text('Zameen / Khet'), findsOneWidget);
    expect(find.text('Fasal seasons'), findsOneWidget);
    expect(find.text('Naya khet'), findsOneWidget);
  });

  testWidgets('farmer can open harvest and season result screen', (tester) async {
    final farmerRepository = FarmerRepository(partyRepository.database);
    await farmerRepository.saveProfile(name: 'Farmer UI Test');
    final fieldId = await farmerRepository.addField(
      name: 'UI Field',
      area: '3',
      areaUnit: 'Acre',
      landStatus: 'Owned',
    );
    await farmerRepository.addSeason(
      fieldId: fieldId,
      crop: 'Chawal',
      season: 'Kharif 2027',
    );

    await tester.pumpWidget(PaddyApp(
      purchaseRepository: repository,
      partyRepository: partyRepository,
      farmerRepository: farmerRepository,
    ));
    await tester.tap(find.text('Zaraat / Farmer'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Chawal'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Harvest, paidawar aur munafa'), findsOneWidget);
    await tester.tap(find.text('Harvest, paidawar aur munafa'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Paidawar aur munafa'), findsOneWidget);
    expect(find.text('Net munafa / nuqsan'), findsOneWidget);
    expect(find.text('Income per Acre'), findsOneWidget);
    expect(find.text('Kharcha per Acre'), findsOneWidget);
    expect(find.text('Per-acre / per-hectare paidawar'), findsOneWidget);
    expect(find.textContaining('3.000 Acre'), findsOneWidget);
    expect(find.text('Harvest add'), findsOneWidget);
    expect(find.text('Income add'), findsOneWidget);
  });

}