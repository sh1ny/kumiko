Map<String, Object?> snapshot({int tabs = 0, int padding = 0}) => {
  'selected': 'A',
  'sidebarCollapsed': false,
  'surfaces': [
    if (tabs > 0)
      {
        'workspace': 'A',
        'layout': {
          'format': 3,
          'activeTab': 't0',
          'recent': <String>[],
          'tabs': [
            for (var i = 0; i < tabs; i++)
              {
                'id': 't$i',
                'focusedPane': 'p$i',
                'root': {
                  'type': 'pane',
                  'id': 'p$i',
                  'kind': 'terminal',
                  'workspace': 'A',
                  'item': 'p$i',
                  'state': {
                    'pad':
                        'x' * (padding ~/ tabs + (i < padding % tabs ? 1 : 0)),
                  },
                },
              },
          ],
        },
      },
  ],
};
