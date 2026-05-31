import re

with open('lib/screens/listing_form_screen.dart', 'r') as f:
    content = f.read()

# Add the helper methods just before the build method
helpers = """
  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.0,
      ),
    );
  }

  Widget _buildSleekTextField({
    required TextEditingController controller,
    required bool isDark,
    String? hintText,
    String? prefixText,
    bool isNumber = false,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      maxLines: maxLines,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        prefixText: prefixText,
        hintText: hintText,
        filled: true,
        fillColor: isDark
            ? Colors.white.withOpacity(0.05)
            : Colors.black.withOpacity(0.03),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      validator: validator,
    );
  }

  @override
  Widget build(BuildContext context) {
"""

content = content.replace("  @override\n  Widget build(BuildContext context) {", helpers)

# Now we need to define isDark inside the build method
build_start = """
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final imageHeaders = {'User-Agent': 'TugTogApp/1.0'};
"""
content = content.replace("""
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final imageHeaders = {'User-Agent': 'TugTogApp/1.0'};
""", build_start)


# Replace Title
content = re.sub(
    r"// Title Input.*?TextFormField\([\s\S]*?validator: \(val\) => val == null \|\| val\.trim\(\)\.isEmpty \? 'Title is required' : null,\n\s+\),",
    r"""// Title Input
                _buildSectionHeader('ALBUM TITLE'),
                const SizedBox(height: 12),
                _buildSleekTextField(
                  controller: _titleController,
                  isDark: isDark,
                  hintText: 'e.g. Hybrid Theory',
                  validator: (val) => val == null || val.trim().isEmpty ? 'Title is required' : null,
                ),""",
    content
)

# Replace Artist
content = re.sub(
    r"// Artist Input.*?TextFormField\([\s\S]*?validator: \(val\) => val == null \|\| val\.trim\(\)\.isEmpty \? 'Artist is required' : null,\n\s+\),",
    r"""// Artist Input
                _buildSectionHeader('ARTIST'),
                const SizedBox(height: 12),
                _buildSleekTextField(
                  controller: _artistController,
                  isDark: isDark,
                  hintText: 'e.g. Linkin Park',
                  validator: (val) => val == null || val.trim().isEmpty ? 'Artist is required' : null,
                ),""",
    content
)

# Replace Year
content = re.sub(
    r"// Year Input.*?TextFormField\([\s\S]*?decoration: const InputDecoration\(labelText: 'RELEASE YEAR'\),\n\s+\),",
    r"""// Year Input
                _buildSectionHeader('RELEASE YEAR'),
                const SizedBox(height: 12),
                _buildSleekTextField(
                  controller: _yearController,
                  isDark: isDark,
                  isNumber: true,
                  hintText: 'e.g. 2000',
                ),""",
    content
)

# Replace Price
content = re.sub(
    r"// Price Input.*?TextFormField\([\s\S]*?return null;\n\s+\},\n\s+\),",
    r"""// Price Input
                _buildSectionHeader('PRICE (PHP)'),
                const SizedBox(height: 12),
                _buildSleekTextField(
                  controller: _priceController,
                  isDark: isDark,
                  isNumber: true,
                  prefixText: '₱ ',
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) return 'Price is required';
                    final price = double.tryParse(val);
                    if (price == null || price <= 0) return 'Enter a valid price';
                    return null;
                  },
                ),""",
    content
)

# Replace Notes
content = re.sub(
    r"// Notes Input.*?TextFormField\([\s\S]*?hintText: 'Any other details about the condition, sleeve, or inclusions\.\.\.',\n\s+\),\n\s+\),",
    r"""// Notes Input
                _buildSectionHeader('ADDITIONAL NOTES'),
                const SizedBox(height: 12),
                _buildSleekTextField(
                  controller: _notesController,
                  isDark: isDark,
                  maxLines: 4,
                  hintText: 'Any other details about the condition, sleeve, or inclusions...',
                ),""",
    content
)

# Update Condition Grade title and chips
content = content.replace("Text(\n                  'GOLDMINE CONDITION GRADE',\n                  style: theme.textTheme.titleLarge,\n                ),", "_buildSectionHeader('GOLDMINE CONDITION GRADE'),")

# Replace Condition Grade Chips
content = re.sub(
    r"borderRadius: BorderRadius\.circular\(AppTheme\.borderRadius\),\n\s+child: Container\(\n\s+padding: const EdgeInsets\.symmetric\(horizontal: 16, vertical: 12\),\n\s+decoration: BoxDecoration\(\n\s+color: isSelected \? AppColors\.primary : AppColors\.surface,\n\s+borderRadius: BorderRadius\.circular\(AppTheme\.borderRadius\),\n\s+border: Border\.all\(color: AppColors\.border, width: 2\),\n\s+boxShadow: isSelected\n\s+\? \[const BoxShadow\(color: AppColors\.border, offset: Offset\(2, 2\)\)\]\n\s+: null,\n\s+\),\n\s+child: Text\(\n\s+grade,\n\s+style: TextStyle\(\n\s+color: isSelected \? Colors\.white : AppColors\.foreground,\n\s+fontWeight: FontWeight\.w900,\n\s+fontSize: 14,\n\s+\),\n\s+\),",
    r"""borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary
                              : (isDark
                                  ? Colors.white.withOpacity(0.05)
                                  : Colors.black.withOpacity(0.03)),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected ? AppColors.primary : Colors.transparent,
                          ),
                        ),
                        child: Text(
                          grade,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : (isDark ? Colors.white70 : Colors.black87),
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            fontSize: 14,
                          ),
                        ),""",
    content
)

# Update Grading Method Title
content = content.replace("Text(\n                  'GRADING METHOD',\n                  style: theme.textTheme.titleLarge,\n                ),", "_buildSectionHeader('GRADING METHOD'),")

# Replace Grading Method Chips
content = re.sub(
    r"borderRadius: BorderRadius\.circular\(AppTheme\.borderRadius\),\n\s+child: Container\(\n\s+height: 50,\n\s+alignment: Alignment\.center,\n\s+decoration: BoxDecoration\(\n\s+color: isSelected \? AppColors\.accent : AppColors\.surface,\n\s+borderRadius: BorderRadius\.circular\(AppTheme\.borderRadius\),\n\s+border: Border\.all\(color: AppColors\.border, width: 2\),\n\s+boxShadow: isSelected\n\s+\? \[const BoxShadow\(color: AppColors\.border, offset: Offset\(2, 2\)\)\]\n\s+: null,\n\s+\),\n\s+child: Text\(\n\s+method,\n\s+style: TextStyle\(\n\s+color: isSelected \? Colors\.white : AppColors\.foreground,\n\s+fontWeight: FontWeight\.bold,\n\s+fontSize: 13,\n\s+\),\n\s+\),",
    r"""borderRadius: BorderRadius.circular(16),
                          child: Container(
                            height: 50,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : (isDark
                                      ? Colors.white.withOpacity(0.05)
                                      : Colors.black.withOpacity(0.03)),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected ? AppColors.primary : Colors.transparent,
                              ),
                            ),
                            child: Text(
                              method,
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : (isDark ? Colors.white70 : Colors.black87),
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),""",
    content
)

# Update Does Skip Title
content = content.replace("Text(\n                    'DOES THE CD SKIP?',\n                    style: theme.textTheme.titleLarge,\n                  ),", "_buildSectionHeader('DOES THE CD SKIP?'),")

# Replace Does Skip Chips
content = re.sub(
    r"borderRadius: BorderRadius\.circular\(AppTheme\.borderRadius\),\n\s+child: Container\(\n\s+height: 50,\n\s+alignment: Alignment\.center,\n\s+decoration: BoxDecoration\(\n\s+color: isSelected \? AppColors\.primary : AppColors\.surface,\n\s+borderRadius: BorderRadius\.circular\(AppTheme\.borderRadius\),\n\s+border: Border\.all\(color: AppColors\.border, width: 2\),\n\s+boxShadow: isSelected\n\s+\? \[const BoxShadow\(color: AppColors\.border, offset: Offset\(2, 2\)\)\]\n\s+: null,\n\s+\),\n\s+child: Text\(\n\s+val \? 'Yes' : 'No',\n\s+style: TextStyle\(\n\s+color: isSelected \? Colors\.white : AppColors\.foreground,\n\s+fontWeight: FontWeight\.bold,\n\s+fontSize: 14,\n\s+\),\n\s+\),",
    r"""borderRadius: BorderRadius.circular(16),
                            child: Container(
                              height: 50,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary
                                    : (isDark
                                        ? Colors.white.withOpacity(0.05)
                                        : Colors.black.withOpacity(0.03)),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected ? AppColors.primary : Colors.transparent,
                                ),
                              ),
                              child: Text(
                                val ? 'Yes' : 'No',
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : (isDark ? Colors.white70 : Colors.black87),
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  fontSize: 14,
                                ),
                              ),""",
    content
)

# Update Genres Input
genres_block = """// Tags Input
                _buildSectionHeader('GENRES & TAGS'),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () => FocusScope.of(context).requestFocus(_tagFocusNode),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withOpacity(0.05)
                          : Colors.black.withOpacity(0.03),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ..._genres.map((tag) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GestureDetector(
                                  onTap: () => _removeTag(tag),
                                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  tag,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        SizedBox(
                          width: 150,
                          child: TextField(
                            controller: _tagController,
                            focusNode: _tagFocusNode,
                            onChanged: _onTagChanged,
                            onSubmitted: (val) => _onTagChanged('$val '),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Type tag...',
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),"""

content = re.sub(r"// Tags Input.*?GestureDetector\([\s\S]*?child: InputDecorator\([\s\S]*?child: Wrap\([\s\S]*?children: \[\n\s+\.\.\._genres\.map\(\(tag\) \{[\s\S]*?\}\),\n\s+SizedBox\([\s\S]*?child: TextField\([\s\S]*?contentPadding: EdgeInsets\.zero,\n\s+\),\n\s+\),\n\s+\),\n\s+\],\n\s+\),\n\s+\),\n\s+\),", genres_block, content)

with open('lib/screens/listing_form_screen.dart', 'w') as f:
    f.write(content)

