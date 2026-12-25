import 'dart:async';

import 'package:postfolio/core/constants/supabase_constants.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:postfolio/features/customers/data/customer_repository.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/supabase_paginated_query.dart';
import 'package:postfolio/core/utils/supabase_repository_support.dart';
import 'package:postfolio/i18n/strings.g.dart';

class SupabaseCustomerRepository
    with SupabaseRepositorySupport
    implements CustomerRepository {
  @override
  final SupabaseClient supabaseClient;
  @override
  final String? effectiveAgentId;
  final _localMutations = StreamController<void>.broadcast();

  SupabaseCustomerRepository(this.supabaseClient, {this.effectiveAgentId});

  void dispose() {
    if (!_localMutations.isClosed) {
      unawaited(_localMutations.close());
    }
  }

  @override
  Stream<Result<List<Customer>, String>> watchCustomers() {
    final currentAgentId = agentId;
    return SupabasePaginatedQuery.watchPaginatedCollection<Customer>(
      client: supabaseClient,
      channelPrefix: 'customers-list',
      table: SupabaseTables.customers,
      filterColumn: 'agent_id',
      filterValue: currentAgentId,
      localMutations: _localMutations.stream,
      fetchAll: () => SupabasePaginatedQuery.fetchAllPages<Customer>(
        fetchPage: (from, to) => supabaseClient
            .from(SupabaseTables.customers)
            .select()
            .eq('agent_id', currentAgentId)
            .order('name', ascending: true)
            .order('id', ascending: true)
            .range(from, to),
        fromJson: Customer.fromJson,
      ),
    );
  }

  @override
  Stream<Result<Customer, String>> watchCustomerById(String id) {
    return supabaseClient
        .from(SupabaseTables.customers)
        .stream(primaryKey: ['id'])
        .eq('id', id)
        .asyncMapToResult((_) async {
          final data = await supabaseClient
              .from(SupabaseTables.customerDetailsView)
              .select()
              .eq('id', id)
              .maybeSingle();
          if (data == null) {
            return Failure<Customer, String>(t.errors.customerNotFound);
          }
          if (data['agent_id'] != agentId) {
            return Failure<Customer, String>(t.errors.unauthorized);
          }
          return Success(Customer.fromJson(data));
        });
  }

  @override
  Future<Result<void, String>> createCustomer(Customer customer) async {
    return _saveCustomer(customer);
  }

  @override
  Future<Result<void, String>> updateCustomer(Customer customer) async {
    return _saveCustomer(customer);
  }

  @override
  Future<Result<void, String>> deleteCustomer(String id) {
    return guardSupabaseCall(() async {
      // One request, one transaction: the customer and its savings account go together.
      // A customer who still owns an OTD/RD is refused by the database (23503) and nothing
      // is removed.
      await supabaseClient.rpc<dynamic>(
        SupabaseRpcs.deleteCustomer,
        params: {'p_id': id, if (isActingAsOther) 'p_agent_id': agentId},
      );
      if (!_localMutations.isClosed) _localMutations.add(null);
    });
  }

  Future<Result<void, String>> _saveCustomer(Customer customer) {
    return guardSupabaseCall(() async {
      await supabaseClient.rpc<dynamic>(
        SupabaseRpcs.saveCustomerWithSbAccount,
        params: {
          'p_id': customer.id,
          'p_name': customer.name,
          'p_phone': customer.phone,
          'p_email': customer.email,
          'p_address': customer.address,
          'p_cif_number': customer.cifNumber,
          'p_date_of_birth': customer.dateOfBirth?.toDateOnlyString(),
          'p_aadhaar_number': customer.aadhaarNumber,
          'p_pan_number': customer.panNumber,
          'p_notes': customer.notes,
          'p_sb_account_number': customer.savingsAccount?.accountNumber,
          'p_nominees':
              customer.savingsAccount?.nominees
                  .map((n) => n.toJson())
                  .toList() ??
              [],
          if (isActingAsOther) 'p_agent_id': agentId,
        },
      );
      if (!_localMutations.isClosed) _localMutations.add(null);
    });
  }
}
