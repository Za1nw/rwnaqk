import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/catalog/views/flash_sale_view.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/flash_sale_campaign_banner.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_banners_slider.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_inline_ad_card.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_horizontal_list.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_carousel.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_banner_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_inline_banners_section.dart';

class _FakeHomeContentNotifier extends HomeContentNotifier {
  _FakeHomeContentNotifier(this._banners, this._flashSale);
  final List<HomeBannerItem> _banners;
  final List<HomeProductItem> _flashSale;

  @override
  HomeContentState build() {
    return HomeContentState(
      banners: _banners,
      flashSale: _flashSale,
      hasLoaded: true,
    );
  }
}

void main() {
  final longProducts = List<HomeProductItem>.generate(
    6,
    (i) => HomeProductItem(
      id: '${i + 1}',
      title: 'بنطال جينز أسود بقصّة قصة ضيقة وخمسة جيوب ومقاس مريح للغاية رقم ${i + 1}',
      brand: 'Tommy Hilfiger',
      price: 14000 + i * 500,
      discountPercent: i.isEven ? 15 : null,
      isFlashSale: i.isEven,
      imageUrl: '',
    ),
  );

  testWidgets('ProductHorizontalList has zero RenderFlex overflow at 320px/360px with long titles & discounts',
      (tester) async {
    for (final width in [320.0, 360.0]) {
      await tester.binding.setSurfaceSize(Size(width, 780));
      final cardW = width < 350 ? 148.0 : 156.0;
      final listH = (cardW / 0.84) + 122.0;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: ProductHorizontalList(
                  items: longProducts,
                  itemWidth: cardW,
                  height: listH,
                  onTap: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('ListingInlineAdCard hides cleanly when no valid banner data exists',
      (tester) async {
    const emptyBanner = HomeBannerItem(
      id: '1',
      titleKey: '',
      subtitleKey: '',
      badgeKey: '',
      imageUrl: '',
    );

    expect(ListingInlineAdCard.pickForListing([emptyBanner]), isNull);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ListingInlineAdCard(banner: emptyBanner),
        ),
      ),
    );
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('FlashSaleScreen renders banner ad when valid banner exists',
      (tester) async {
    const banner = HomeBannerItem(
      id: 'b1',
      titleKey: 'تخفيضات الموسم الكبرى',
      subtitleKey: 'خصومات تصل إلى 50%',
      badgeKey: 'عرض خاص',
      imageUrl: '',
      placements: [BannerPlacements.flashSaleScreen],
    );

    await tester.binding.setSurfaceSize(const Size(360, 780));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeContentProvider.overrideWith(
            () => _FakeHomeContentNotifier([banner], [longProducts.first]),
          ),
        ],
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: FlashSaleScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(FlashSaleCampaignBanner), findsOneWidget);
    expect(find.text('تخفيضات الموسم الكبرى'), findsOneWidget);
    expect(find.text('الأعلى خصماً'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('FlashSaleScreen hides banner ad cleanly when no banner exists',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeContentProvider.overrideWith(
            () => _FakeHomeContentNotifier(const [], [longProducts.first]),
          ),
        ],
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: FlashSaleScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(FlashSaleCampaignBanner), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('ListingBannersSlider handles 5 banners swipe, 1 banner without dots, and 0 banners at 320px',
      (tester) async {
    final fiveBanners = List<HomeBannerItem>.generate(
      5,
      (i) => HomeBannerItem(
        id: 'p$i',
        titleKey: 'عرض القائمة رقم ${i + 1}',
        subtitleKey: 'وصف مختصر للعرض رقم ${i + 1}',
        badgeKey: 'عرض ${i + 1}',
        imageUrl: '',
        placements: const [BannerPlacements.productsListing],
      ),
    );

    await tester.binding.setSurfaceSize(const Size(320, 780));

    // 5 banners -> renders slider + dots + supports horizontal swipe
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListingBannersSlider(
              banners: fiveBanners,
              enableAutoPlay: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('عرض القائمة رقم 1'), findsOneWidget);
    expect(find.byType(AnimatedContainer), findsNWidgets(5));
    await tester.drag(find.byType(PageView), const Offset(280, 0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 1 banner -> no page indicator dots
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListingBannersSlider(
              banners: [fiveBanners.first],
              enableAutoPlay: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AnimatedContainer), findsNothing);
    expect(tester.takeException(), isNull);

    // 0 banners -> empty
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ListingBannersSlider(banners: [], enableAutoPlay: false),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(PageView), findsNothing);

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('FlashSaleCampaignBanner auto-plays, swipes, and hides chips for 1 banner',
      (tester) async {
    const banners = [
      HomeBannerItem(
        id: 'f1',
        titleKey: 'حملة التخفيضات الأولى',
        subtitleKey: 'وصف الحملة الأولى',
        badgeKey: 'خصم 50%',
        imageUrl: '',
        placements: [BannerPlacements.flashSaleScreen],
      ),
      HomeBannerItem(
        id: 'f2',
        titleKey: 'حملة نهاية الأسبوع',
        subtitleKey: 'وصف الحملة الثانية',
        badgeKey: 'عرض سريع',
        imageUrl: '',
        placements: [BannerPlacements.flashSaleScreen],
      ),
    ];

    await tester.binding.setSurfaceSize(const Size(360, 780));
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: FlashSaleCampaignBanner(banners: banners),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('حملة التخفيضات الأولى'), findsOneWidget);

    // Auto-play advances after 4.5s
    await tester.pump(const Duration(milliseconds: 4600));
    await tester.pumpAndSettle();
    expect(find.text('حملة نهاية الأسبوع'), findsOneWidget);

    // Tapping chip animates back to first banner
    await tester.tap(find.text('خصم 50%').last);
    await tester.pumpAndSettle();
    expect(find.text('حملة التخفيضات الأولى'), findsOneWidget);

    // 1 banner -> switcher chips hidden
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: FlashSaleCampaignBanner(banners: [banners.first]),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ListView), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('HomeBannerSection and HomeInlineBannersSection hide when empty and render only assigned placement banners',
      (tester) async {
    const homeTopBanner = HomeBannerItem(
      id: 'top1',
      titleKey: 'عرض أعلى الرئيسية',
      subtitleKey: 'وصف',
      badgeKey: 'حصري',
      imageUrl: '',
      placements: [BannerPlacements.homeTop],
      placementOrders: {BannerPlacements.homeTop: 1},
    );
    const homeSectionsBanner = HomeBannerItem(
      id: 'sec1',
      titleKey: 'عرض بين الأقسام',
      subtitleKey: 'وصف',
      badgeKey: 'جديد',
      imageUrl: '',
      placements: [BannerPlacements.homeSections],
      placementOrders: {BannerPlacements.homeSections: 1},
    );

    // 1. Both empty -> both hide cleanly without BannerCarousel
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeContentProvider.overrideWith(
            () => _FakeHomeContentNotifier(const [], const []),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                HomeBannerSection(),
                HomeInlineBannersSection(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(BannerCarousel), findsNothing);

    // 2. Only home_top & home_sections assigned -> each renders its own banner
    await tester.binding.setSurfaceSize(const Size(400, 800));
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('populated_banners'),
        overrides: [
          homeContentProvider.overrideWith(
            () => _FakeHomeContentNotifier(
              const [homeTopBanner, homeSectionsBanner],
              const [],
            ),
          ),
        ],
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    HomeBannerSection(),
                    HomeInlineBannersSection(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(BannerCarousel), findsOneWidget);
    expect(find.byType(HomeInlineBannersSection), findsOneWidget);
    expect(find.text('عرض أعلى الرئيسية'), findsOneWidget);
    expect(find.text('عرض بين الأقسام'), findsOneWidget);
    expect(find.text('اكتشف العرض'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });
}
