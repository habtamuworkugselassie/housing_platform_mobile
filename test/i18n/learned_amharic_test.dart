import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/models/market_model.dart';

/// A category's Amharic name and a listing's Amharic description come from the server beside the
/// English. They must show to an Amharic reader, and not to an English one.
void main() {
  tearDown(() => setActiveTranslations(AppLanguage.english, const {}));

  test('a listing shows the Amharic category and description the server sent', () {
    final listing = MarketListing.fromJson({
      'id': '1',
      'slug': 'cable',
      'title': 'Power cable',
      'categoryNameEn': 'Electrical',
      'categoryNameAm': 'ኤሌክትሪክ',
      'descriptionEn': 'Copper cable.',
      'descriptionAm': 'የመዳብ ገመድ።',
      'seller': {'id': 's', 'name': 'Seller'},
    });

    setActiveTranslations(AppLanguage.amharic, const {'Save': 'አስቀምጥ'});
    expect(tr(listing.categoryName), 'ኤሌክትሪክ');
    expect(tr(listing.description!), 'የመዳብ ገመድ።');

    setActiveTranslations(AppLanguage.english, const {});
    expect(tr(listing.categoryName), 'Electrical');
  });

  test('a value with no Amharic stays as it is', () {
    learnAmharic('Steel', null);
    setActiveTranslations(AppLanguage.amharic, const {'Save': 'አስቀምጥ'});
    expect(tr('Steel'), 'Steel');
  });
}
