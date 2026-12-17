import 'ledger_command.dart';

/// `ledger remove <id>`.
class RemoveCommand extends LedgerCommand {
  RemoveCommand(super.context);

  @override
  String get name => 'remove';

  @override
  String get description => 'Delete an entry by id.';

  @override
  String get invocation => 'ledger remove <id>';

  @override
  int run() {
    final rest = argResults!.rest;
    final id = rest.length == 1 ? int.tryParse(rest.single) : null;
    if (id == null) usageException('Expected one numeric <id>.');
    if (context.ledger.remove(id) == null) usageException('No entry #$id.');
    context.out.writeln('Removed #$id.');
    return 0;
  }
}
