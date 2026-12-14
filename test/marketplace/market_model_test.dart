import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/data/directory_categories.dart';
import 'package:housing_platform_mobile/core/models/market_model.dart';
import 'package:housing_platform_mobile/core/models/property_model.dart';

void main() {
  group('MarketListing', () {
    test('reads the API record and puts the primary image first', () {
      final l = MarketListing.fromJson({
        'id': 'a1',
        'slug': 'opc-cement',
        'kind': 'PRODUCT',
        'categoryNameEn': 'Cement',
        'baseUnit': 'bag',
        'title': 'OPC cement',
        'priceModel': 'PER_UNIT',
        'unitPrice': 1200,
        'currency': 'ETB',
        'unit': null,
        'vatInclusive': false,
        'stockQty': 0,
        'deliveryAreas': ['Addis Ababa', 'Adama'],
        'attributes': {'grade': '42.5N', 'bagWeightKg': 50, 'sulphateResistant': true, 'empty': ''},
        'images': [
          {'imageUrl': '/b.jpg', 'displayOrder': 1, 'isPrimary': false},
          {'imageUrl': '/a.jpg', 'displayOrder': 2, 'isPrimary': true},
        ],
        'documents': [
          {'url': '/d.pdf', 'fileName': 'datasheet.pdf', 'caption': null},
        ],
        'seller': {'id': 's1', 'name': 'Abay Cement', 'type': 'SUPPLIER', 'verified': true, 'reviewCount': 0},
      });
      expect(l.imageUrls, ['/a.jpg', '/b.jpg']);
      expect(l.unit, 'bag');
      expect(l.priceLabel, 'ETB 1,200 / bag');
      expect(l.vatInclusive, isFalse);
      expect(l.inStock, isFalse);
      expect(l.readableAttributes, {'Grade': '42.5N', 'Bag weight kg': '50', 'Sulphate resistant': 'Yes'});
      expect(l.documents.single.name, 'datasheet.pdf');
      expect(l.seller.verified, isTrue);
    });

    test('price labels for every price model', () {
      MarketListing of(Map<String, dynamic> price) => MarketListing.fromJson({'title': 't', 'seller': {}, ...price});
      // Same wording as the web: currency first, whole birr.
      expect(of({'priceModel': 'FIXED', 'unitPrice': 2500.4}).priceLabel, 'ETB 2,500');
      final range = of({'priceModel': 'RANGE', 'priceFrom': 5000, 'priceTo': 9000});
      expect(range.priceLabel, 'from ETB 5,000');
      expect(range.priceUpToLabel, 'up to ETB 9,000');
      expect(of({'priceModel': 'RANGE', 'priceFrom': 5000}).priceUpToLabel, isNull);
      expect(of({'priceModel': 'ON_REQUEST'}).priceLabel, 'Price on request');
      // A fixed price with no amount is not shown as zero.
      expect(of({'priceModel': 'FIXED'}).hasPrice, isFalse);
    });

    test('a service, and a product with untracked stock, have no stock label', () {
      expect(MarketListing.fromJson({'kind': 'SERVICE', 'stockQty': 0, 'seller': {}}).inStock, isNull);
      expect(MarketListing.fromJson({'kind': 'PRODUCT', 'seller': {}}).inStock, isNull);
    });
  });

  group('Tender', () {
    Tender of(Map<String, dynamic> extra) => Tender.fromJson({'reference': 'TND-1', 'title': 't', 'developer': {}, ...extra});

    test('budget is hidden unless the developer shows it', () {
      expect(of({'budgetMin': 1000, 'budgetMax': 2000, 'budgetVisible': false}).budgetLabel, 'Budget undisclosed');
      expect(of({'budgetMin': 1000, 'budgetMax': 2000, 'budgetVisible': true}).budgetLabel, 'ETB 1,000 to 2,000');
      expect(of({'budgetMax': 2000, 'budgetVisible': true}).budgetLabel, 'up to ETB 2,000');
    });

    test('deadline wording', () {
      final now = DateTime(2026, 12, 14, 12);
      expect(of({'status': 'OPEN', 'submissionDeadline': '2026-12-17T13:00:00'}).deadlineLabel(now), 'Closes in 3 days');
      expect(of({'status': 'OPEN', 'submissionDeadline': '2026-12-14T17:30:00'}).deadlineLabel(now), 'Closes in 5 hours');
      expect(of({'status': 'OPEN', 'submissionDeadline': '2026-12-13T12:00:00'}).deadlineLabel(now), 'Deadline passed');
      expect(of({'status': 'AWARDED', 'submissionDeadline': '2026-12-20T12:00:00'}).deadlineLabel(now), 'Closed');
      expect(of({'status': 'OPEN'}).deadlineLabel(now), isNull);
    });

    test('null questions and documents read as empty', () {
      final t = of({'questions': null, 'documents': null, 'eligibleOrgTypes': ['CONTRACTOR']});
      expect(t.questions, isEmpty);
      expect(t.documents, isEmpty);
      expect(t.eligibleOrgTypes, ['CONTRACTOR']);
    });
  });

  test('property price shows its currency, and a rental its period', () {
    PropertyModel of(Map<String, dynamic> j) => PropertyModel.fromJson({'id': 'p', 'title': 't', ...j});
    expect(of({'priceETB': 4500000}).priceLabel, 'ETB 4,500,000');
    expect(of({'priceETB': 25000, 'category': 'FOR_RENTAL'}).priceLabel, 'ETB 25,000 / mo');
    expect(of({'priceUSD': 80000}).priceLabel, 'USD 80,000');
  });

  test('the Directory lists the same eight company types as the web', () {
    expect(directoryCategories.map((c) => c.type), [
      'REAL_ESTATE_COMPANY',
      'BANK',
      'INSURANCE',
      'CONTRACTOR',
      'CONSULTANT_ARCHITECT',
      'SUPPLIER',
      'FINISHING_CONTRACTOR',
      'MEDIA_COMPANY',
    ]);
  });
}
