export function shouldBootstrapAuthOnly(pathname: string): boolean {
	return pathname === '/account/security'
		|| pathname === '/login'
		|| pathname.startsWith('/login/')
		|| pathname === '/invite'
		|| pathname.startsWith('/invite/');
}
