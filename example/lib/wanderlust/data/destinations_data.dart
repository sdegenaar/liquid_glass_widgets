import '../models/destination.dart';

/// Curated luxury travel destinations for the Wanderlust showcase.
const List<Destination> sampleDestinations = [
  Destination(
    id: '9',
    name: 'Maple Garden Ryokan',
    location: 'Kyoto, Japan',
    description: 'Tatami suite over a koi pond in peak autumn',
    longDescription:
        'A quiet, family-run ryokan where sliding shoji screens open onto a moss '
        'garden and a pond of koi, framed by Japanese maples at their crimson '
        'peak. Kaiseki dinners and a private cypress onsen complete the stay.',
    pricePerNight: 720.0,
    rating: 4.9,
    reviewCount: 143,
    heroImage: 'assets/wanderlust/kyoto_ryokan.jpg',
    category: 'Culture',
    maxGuests: 4,
    bedrooms: 2,
    bathrooms: 1,
    amenities: [
      'Private Onsen',
      'Kaiseki Dinner',
      'Garden View',
      'Tea Ceremony',
      'Concierge',
      'Spa Services',
    ],
    hostName: 'Haruka Tanaka',
    hostAvatar: 'assets/wanderlust/host_haruka.jpg',
  ),
  Destination(
    id: '8',
    name: 'Overwater Villa Maldives',
    location: 'Baa Atoll, Maldives',
    description: 'Thatched villa on stilts above a turquoise lagoon',
    longDescription:
        'Step from your private deck straight into a crystal-clear lagoon. This '
        'timber-and-thatch villa floats above a protected reef, with sunset '
        'views, a plunge pool, and a sandbank picnic arranged on request.',
    pricePerNight: 1650.0,
    rating: 5.0,
    reviewCount: 168,
    heroImage: 'assets/wanderlust/maldives_villa.jpg',
    category: 'Beach',
    maxGuests: 2,
    bedrooms: 1,
    bathrooms: 1,
    amenities: [
      'Ocean Access',
      'Private Pool',
      'Spa Services',
      'Snorkelling',
      'Chef Available',
      'Sunset Deck',
    ],
    hostName: 'Aishath Naseem',
    hostAvatar: 'assets/wanderlust/host_aishath.jpg',
  ),
  Destination(
    id: '7',
    name: 'Terrace Villa Positano',
    location: 'Amalfi Coast, Italy',
    description: 'Lemon-scented terraces above the Tyrrhenian Sea',
    longDescription:
        'Stacked above the village of Positano, this pastel villa spills down the '
        'cliff in a cascade of private terraces draped in bougainvillea. Take '
        'breakfast above the harbour, swim off the rocks below, and let the '
        'boat captain handle the rest.',
    pricePerNight: 980.0,
    rating: 4.9,
    reviewCount: 211,
    heroImage: 'assets/wanderlust/amalfi_coast.jpg',
    category: 'Coast',
    maxGuests: 6,
    bedrooms: 3,
    bathrooms: 3,
    amenities: [
      'Private Terrace',
      'Sea View',
      'Boat Transfers',
      'Chef Available',
      'Concierge',
      'Pool',
    ],
    hostName: 'Giulia Ferrante',
    hostAvatar: 'assets/wanderlust/host_giulia.jpg',
  ),
  Destination(
    id: '10',
    name: 'Blue Medina Riad',
    location: 'Chefchaouen, Morocco',
    description: 'Hand-painted riad in the blue city of the Rif',
    longDescription:
        'Wind up a staircase of cobalt and sky-blue to a restored riad with a '
        'carved cedar door, hand-knotted rugs, and a rooftop terrace overlooking '
        'the Rif mountains. Mint tea is always on.',
    pricePerNight: 390.0,
    rating: 4.8,
    reviewCount: 119,
    heroImage: 'assets/wanderlust/chefchaouen_riad.jpg',
    category: 'Culture',
    maxGuests: 6,
    bedrooms: 3,
    bathrooms: 2,
    amenities: [
      'Rooftop Terrace',
      'Traditional Decor',
      'Chef Included',
      'Guided Tours',
      'Courtyard',
      'Pool',
    ],
    hostName: 'Yasmine El Idrissi',
    hostAvatar: 'assets/wanderlust/host_yasmine.jpg',
  ),
  Destination(
    id: '1',
    name: 'Cliffside Villa Santorini',
    location: 'Santorini, Greece',
    description: 'Infinity pool overlooking the Aegean Sea',
    longDescription:
        'Experience unparalleled luxury in this stunning cliffside villa perched on the caldera. '
        'Wake up to breathtaking sunrises over the Aegean Sea, relax by your private infinity pool, '
        'and immerse yourself in the iconic white-washed architecture of Santorini.',
    pricePerNight: 850.0,
    rating: 4.9,
    reviewCount: 127,
    heroImage: 'assets/wanderlust/santorini_villa.jpg',
    category: 'Beach',
    maxGuests: 6,
    bedrooms: 3,
    bathrooms: 3,
    amenities: [
      'Private Pool',
      'Ocean View',
      'Hot Tub',
      'Chef Available',
      'Concierge',
      'Beach Access',
    ],
    hostName: 'Elena Papadopoulos',
    hostAvatar: 'assets/wanderlust/host_elena.jpg',
  ),
  Destination(
    id: '2',
    name: 'Modern Mountain Chalet',
    location: 'Zermatt, Switzerland',
    description: 'Floor-to-ceiling windows with Matterhorn views',
    longDescription:
        'This architectural masterpiece combines contemporary luxury with alpine charm. '
        'Floor-to-ceiling windows frame the iconic Matterhorn, while the interior features '
        'sleek design, a private spa, and world-class amenities. Perfect for winter ski adventures '
        'or summer mountain retreats.',
    pricePerNight: 1250.0,
    rating: 5.0,
    reviewCount: 89,
    heroImage: 'assets/wanderlust/zermatt_chalet.jpg',
    category: 'Mountain',
    maxGuests: 8,
    bedrooms: 4,
    bathrooms: 4,
    amenities: [
      'Ski-in/Ski-out',
      'Private Spa',
      'Wine Cellar',
      'Fireplace',
      'Mountain View',
      'Heated Floors',
    ],
    hostName: 'Klaus Müller',
    hostAvatar: 'assets/wanderlust/host_klaus.jpg',
  ),
  Destination(
    id: '3',
    name: 'Desert Oasis Retreat',
    location: 'Marrakech, Morocco',
    description: 'Private riad with traditional hammam',
    longDescription:
        'Discover the magic of Morocco in this restored 19th-century riad. '
        'Hidden behind ancient walls lies a tranquil oasis featuring intricate tilework, '
        'lush gardens, a private hammam, and a rooftop terrace with panoramic views of '
        'the Atlas Mountains.',
    pricePerNight: 680.0,
    rating: 4.8,
    reviewCount: 156,
    heroImage: 'assets/wanderlust/marrakech_riad.jpg',
    category: 'Desert',
    maxGuests: 10,
    bedrooms: 5,
    bathrooms: 5,
    amenities: [
      'Private Hammam',
      'Rooftop Terrace',
      'Traditional Decor',
      'Chef Included',
      'Guided Tours',
      'Pool',
    ],
    hostName: 'Amina Benali',
    hostAvatar: 'assets/wanderlust/host_amina.jpg',
  ),
  Destination(
    id: '4',
    name: 'Overwater Bungalow Paradise',
    location: 'Bora Bora, French Polynesia',
    description: 'Glass floor panels reveal turquoise lagoon below',
    longDescription:
        'Your private overwater sanctuary awaits in the heart of the South Pacific. '
        'This luxurious bungalow features glass floor panels for lagoon viewing, '
        'direct ocean access, outdoor shower, and unobstructed views of Mount Otemanu. '
        'Paradise redefined.',
    pricePerNight: 1450.0,
    rating: 5.0,
    reviewCount: 203,
    heroImage: 'assets/wanderlust/borabora_bungalow.jpg',
    category: 'Beach',
    maxGuests: 2,
    bedrooms: 1,
    bathrooms: 1,
    amenities: [
      'Ocean Access',
      'Glass Floor',
      'Private Deck',
      'Outdoor Shower',
      'Spa Services',
      'Kayaks Included',
    ],
    hostName: 'Teiva Dupont',
    hostAvatar: 'assets/wanderlust/host_teiva.jpg',
  ),
  Destination(
    id: '5',
    name: 'Manhattan Penthouse',
    location: 'New York City, USA',
    description: '360° skyline views from Central Park West',
    longDescription:
        'Live like royalty in this ultra-modern penthouse overlooking Central Park. '
        'Three-story glass walls offer panoramic views of the Manhattan skyline, '
        'while the interior showcases museum-quality art, a private cinema, '
        'and a chef\'s kitchen perfect for entertaining.',
    pricePerNight: 2100.0,
    rating: 4.9,
    reviewCount: 94,
    heroImage: 'assets/wanderlust/nyc_penthouse.jpg',
    category: 'City',
    maxGuests: 6,
    bedrooms: 3,
    bathrooms: 4,
    amenities: [
      'City Views',
      'Private Cinema',
      'Rooftop Terrace',
      'Concierge 24/7',
      'Gym Access',
      'Art Collection',
    ],
    hostName: 'Marcus Chen',
    hostAvatar: 'assets/wanderlust/host_marcus.jpg',
  ),
  Destination(
    id: '6',
    name: 'Rainforest Treehouse',
    location: 'Ubud, Bali',
    description: 'Suspended among ancient bamboo forests',
    longDescription:
        'Reconnect with nature in this architectural marvel suspended in the Balinese jungle. '
        'Bamboo construction, open-air design, and panoramic forest views create an '
        'unforgettable experience. Fall asleep to the sounds of the rainforest and wake '
        'up to monkeys playing in the canopy.',
    pricePerNight: 420.0,
    rating: 4.7,
    reviewCount: 178,
    heroImage: 'assets/wanderlust/bali_treehouse.jpg',
    category: 'Jungle',
    maxGuests: 2,
    bedrooms: 1,
    bathrooms: 1,
    amenities: [
      'Jungle Views',
      'Outdoor Bath',
      'Infinity Pool',
      'Yoga Deck',
      'Breakfast Included',
      'Nature Tours',
    ],
    hostName: 'Made Suartika',
    hostAvatar: 'assets/wanderlust/host_made.jpg',
  ),
];
