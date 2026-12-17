// Directory badges contribute their counts to Flutter's accessible name.
export function staffButton(page, label) {
  const name = ['Students', 'Guardians', 'Staff', 'Teachers'].includes(label)
    ? new RegExp('^' + label + '(?: [0-9]+)?$')
    : label
  return page.getByRole('button', {name, exact:true}).first()
}
