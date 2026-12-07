import theme from 'daisyui/theme';
import brand from '../../design-system/tokens.json' with { type: 'json' };
import { adminThemes } from './src/lib/design.ts';

export default function registerThemes(api) {
	for (const options of adminThemes(brand))
		theme({ themecontroller: false, ...options }).handler(api);
}
