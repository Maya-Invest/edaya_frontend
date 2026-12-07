import { expect, test } from 'bun:test';
import { deliveryFilters, jobFilters } from './filters';

test('delivery links retain their exact dashboard cutoff and the chosen channel', () => {
	const params = new URLSearchParams('from=2026-11-01&to=2026-11-07&until=2026-11-07T12:00:00.000Z&channel=whatsapp&outcome=uncertain');
	expect(deliveryFilters(params)).toMatchObject({ from: '2026-11-01T00:00:00.000Z', to: '2026-11-07T12:00:00.000Z', channel: 'whatsapp', outcome: 'uncertain' });
	params.set('to', '2026-11-08');
	expect(deliveryFilters(params).to).toBe('2026-11-08T23:59:59.999Z');
});

test('job links retain ineligible filters and ignore malformed dates', () => {
	expect(jobFilters(new URLSearchParams('schoolId=s&from=2026-02-30&kind=document.render&retryable=false'))).toMatchObject({ schoolId: 's', kind: 'document.render', retryable: false, from: undefined });
});
