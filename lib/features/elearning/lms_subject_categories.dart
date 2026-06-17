/// Subject lines for LMS catalog (must match backend `LMS_SUBJECT_CATEGORIES`).
const List<String> kLmsSubjectCategorySlugs = [
  'science',
  'math',
  'english',
  'urdu',
  'arabic',
  'quranpak',
  'tasbih_taraweh',
];

const Map<String, String> kLmsSubjectCategoryLabels = {
  'all': 'All categories',
  'science': 'Science',
  'math': 'Math',
  'english': 'English',
  'urdu': 'Urdu',
  'arabic': 'Arabic',
  'quranpak': 'Quran pak',
  'tasbih_taraweh': 'Tasbih taraweh',
};

const Map<String, String> kLmsStatusFilterLabels = {
  'all': 'All status',
  'published': 'Published',
  'draft': 'Drafted',
};
